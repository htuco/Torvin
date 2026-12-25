using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Prenos između mojih kartica, i s izgubljene ili ukradene, nad pravim SQL Serverom: dva istovremena zahtjeva, prevod
// "moje strane" u historiji, Početna i zatvaranje kartice poslije prebacivanja
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class BalanceMoveSqlServerTests(SqlServerFixture database)
{
    private sealed class TestCurrentUser(int userId, string role = AppRoles.User) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role { get; } = role;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static TransactionService Transactions(TorvinDbContext context, int userId) =>
        new(context, new TestCurrentUser(userId), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

    private static CardService Cards(TorvinDbContext context, int userId, string role = AppRoles.User) =>
        new(context, new TestCurrentUser(userId, role), new EmailCodeService(context), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<CardService>.Instance);

    // Vlasnik s izgubljenom karticom 1111 (120 BAM) i dvije aktivne kartice 2222 i 3333 (po 30 BAM)
    private async Task<(int OwnerId, int LostId, int FirstId, int SecondId)> OwnerAsync()
    {
        await using var context = database.CreateContext();
        var owner = await TestUsers.AddAsync(context, $"mov.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var lost = await TestCards.AddAsync(context, owner, 120m, CardStatusCodes.Lost, last4: "1111");
        var first = await TestCards.AddAsync(context, owner, 30m, isDefault: true, last4: "2222");
        var second = await TestCards.AddAsync(context, owner, 30m, last4: "3333");
        return (owner.Id, lost.Id, first.Id, second.Id);
    }

    private async Task<decimal> BalanceAsync(int cardId)
    {
        await using var context = database.CreateContext();
        return await context.Cards.Where(c => c.Id == cardId).Select(c => c.Balance).SingleAsync();
    }

    [Fact]
    public async Task TwoMovesFromSameCard_MoveTheBalanceOnlyOnce()
    {
        var (ownerId, lostId, firstId, secondId) = await OwnerAsync();

        // Oba zahtjeva pročitaju balans 120, a drugi se snimi prvi. Bez RowVersion bi 120 stiglo dva puta
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Transactions(other, ownerId).MoveBalanceAsync(lostId, new CardBalanceMoveRequest { ToCardId = secondId });
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => Transactions(context, ownerId).MoveBalanceAsync(lostId, new CardBalanceMoveRequest { ToCardId = firstId }));

        Assert.Equal(CardService.Conflict, exception.Message);
        Assert.Equal(0m, await BalanceAsync(lostId));
        Assert.Equal(30m, await BalanceAsync(firstId));
        Assert.Equal(150m, await BalanceAsync(secondId));
    }

    [Fact]
    public async Task TwoTransfersFromActiveCard_OnlyOneSpendsTheBalance()
    {
        var (ownerId, _, fromId, toId) = await OwnerAsync();

        // Oba prenosa pročitaju balans 30, a zajedno traže 40
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Transactions(other, ownerId).MoveBalanceAsync(fromId, new CardBalanceMoveRequest { ToCardId = toId, Amount = 20m });
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => Transactions(context, ownerId)
            .MoveBalanceAsync(fromId, new CardBalanceMoveRequest { ToCardId = toId, Amount = 20m }));

        Assert.Equal(CardService.Conflict, exception.Message);
        Assert.Equal(10m, await BalanceAsync(fromId));
        Assert.Equal(50m, await BalanceAsync(toId));
    }

    [Fact]
    public async Task AfterMove_HistoryShowsEachCardsSide_DashboardTotalIsSame_AndAdminCanClose()
    {
        var (ownerId, lostId, firstId, _) = await OwnerAsync();
        int adminId;
        await using (var setup = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(setup, $"adm.{Guid.NewGuid():N}"[..30], AppRoles.Admin)).Id;
        }

        await using var context = database.CreateContext();
        var service = Transactions(context, ownerId);
        var totalBefore = await context.Cards.Where(c => c.UserId == ownerId).SumAsync(c => c.Balance);

        var moved = await service.MoveBalanceAsync(lostId, new CardBalanceMoveRequest { ToCardId = firstId });

        var all = await service.GetMineAsync(new TransactionSearchObject());
        var onTarget = await service.GetMineAsync(new TransactionSearchObject { CardId = firstId });
        var receivedOnSource = await service.GetMineAsync(
            new TransactionSearchObject { CardId = lostId, Direction = TransactionDirection.Received });
        Assert.Equal(TransactionDirection.Sent, Assert.Single(all.Items).Direction);
        var target = Assert.Single(onTarget.Items);
        Assert.Equal(TransactionDirection.Received, target.Direction);
        Assert.Equal("2222", target.MyCardLast4Digits);
        Assert.Equal("1111", target.CounterpartyCardLast4Digits);
        Assert.Equal(0, receivedOnSource.TotalCount);
        Assert.Equal(TransactionTypeCodes.OwnCardTransfer, (await service.GetMineByIdAsync(moved.Id)).TransactionTypeCode);

        Assert.Equal(totalBefore, await context.Cards.Where(c => c.UserId == ownerId).SumAsync(c => c.Balance));

        await using var adminContext = database.CreateContext();
        var closed = await adminContext.CardStatuses.SingleAsync(s => s.Code == CardStatusCodes.Closed);
        var card = await Cards(adminContext, adminId, AppRoles.Admin).ChangeStatusAsync(lostId,
            new CardStatusChangeRequest { CardStatusId = closed.Id, Reason = "Balans prebačen, kartica se gasi." });
        Assert.Equal(CardStatusCodes.Closed, card.CardStatusCode);
    }
}
