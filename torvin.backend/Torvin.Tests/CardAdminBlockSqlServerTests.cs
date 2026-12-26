using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Oznaka "blokirao administrator" dolazi iz audit traga (rola onoga ko je blokirao), pa se upit provjerava i na
// pravom SQL Serveru, a ne samo u bazi u memoriji
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class CardAdminBlockSqlServerTests(SqlServerFixture database)
{
    private sealed class TestCurrentUser(int userId, string role) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role { get; } = role;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static CardService Service(TorvinDbContext context, int userId, string role = AppRoles.User) =>
        new(context, new TestCurrentUser(userId, role), new EmailCodeService(context), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<CardService>.Instance);

    [Fact]
    public async Task ListAndDetails_MarkOnlyTheCardBlockedByAdmin()
    {
        int ownerId, byAdminId, byOwnerId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"blk.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var admin = await TestUsers.AddAsync(context, $"adm.{Guid.NewGuid():N}"[..30], AppRoles.Admin);
            ownerId = owner.Id;
            byAdminId = (await TestCards.AddAsync(context, owner, 0m, last4: "1111")).Id;
            byOwnerId = (await TestCards.AddAsync(context, owner, 0m, last4: "2222")).Id;

            var blockedId = await context.CardStatuses.Where(s => s.Code == CardStatusCodes.Blocked)
                .Select(s => s.Id).SingleAsync();
            await Service(context, admin.Id, AppRoles.Admin).ChangeStatusAsync(byAdminId,
                new CardStatusChangeRequest { CardStatusId = blockedId, Reason = "Sumnjiva aktivnost." });
            await Service(context, owner.Id).BlockAsync(byOwnerId);
        }

        await using var check = database.CreateContext();
        var service = Service(check, ownerId);
        var page = await service.GetMineAsync(new CardSearchObject());

        Assert.True(page.Items.Single(c => c.Id == byAdminId).IsBlockedByAdmin);
        Assert.False(page.Items.Single(c => c.Id == byOwnerId).IsBlockedByAdmin);
        Assert.True((await service.GetMineByIdAsync(byAdminId)).IsBlockedByAdmin);
    }

    // Vlasnik blokira karticu, a u isto vrijeme je prijavi kao izgubljenu. Drugi upis padne na RowVersion i ne
    // ostavlja audit zapis, jer se zapis snima zajedno sa statusom
    [Fact]
    public async Task TwoStatusChangesOfSameCard_OnlyTheWinnerIsAudited()
    {
        int ownerId, cardId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"aud.{Guid.NewGuid():N}"[..30], AppRoles.User);
            ownerId = owner.Id;
            cardId = (await TestCards.AddAsync(context, owner, 0m, last4: "3333")).Id;
        }

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, ownerId).ReportAsync(cardId, new CardReportRequest { Reason = CardReportReason.Lost });
        });
        await using (var context = database.CreateContext(competing))
        {
            var exception = await Assert.ThrowsAsync<BusinessException>(() => Service(context, ownerId).BlockAsync(cardId));
            Assert.Equal(CardService.Conflict, exception.Message);
        }

        await using var check = database.CreateContext();
        var entry = await check.AuditLogs.SingleAsync(a => a.EntityType == nameof(Card) && a.EntityId == cardId);
        Assert.Equal(AuditActions.CardStatusChanged, entry.Action);
        Assert.Equal("""{"Status":"Lost"}""", entry.NewValues);
    }

    // Admin preuzima blokadu vlasnika, a vlasnik je u međuvremenu deblokirao karticu. Status se ne mijenja, pa bi bez
    // provjere RowVersion ostao zapis o blokadi admina na aktivnoj kartici
    [Fact]
    public async Task AdminTakesOverBlock_WhileOwnerUnblocks_IsConflict()
    {
        int ownerId, adminId, cardId, blockedId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"tko.{Guid.NewGuid():N}"[..30], AppRoles.User);
            adminId = (await TestUsers.AddAsync(context, $"tka.{Guid.NewGuid():N}"[..30], AppRoles.Admin)).Id;
            ownerId = owner.Id;
            cardId = (await TestCards.AddAsync(context, owner, 10m, last4: "4343")).Id;
            blockedId = await context.CardStatuses.Where(s => s.Code == CardStatusCodes.Blocked).Select(s => s.Id).SingleAsync();
            await Service(context, ownerId).BlockAsync(cardId);
        }

        var takeOver = new CardStatusChangeRequest { CardStatusId = blockedId, Reason = "Sumnjiva aktivnost." };
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, ownerId).UnblockAsync(cardId);
        });
        await using (var context = database.CreateContext(competing))
        {
            var exception = await Assert.ThrowsAsync<BusinessException>(
                () => Service(context, adminId, AppRoles.Admin).ChangeStatusAsync(cardId, takeOver));
            Assert.Equal(CardService.Conflict, exception.Message);
        }

        await using var check = database.CreateContext();
        Assert.Equal(CardStatusCodes.Active, (await Service(check, ownerId).GetMineByIdAsync(cardId)).CardStatusCode);
        Assert.False(await check.AuditLogs.AnyAsync(a => a.EntityType == nameof(Card) && a.EntityId == cardId
            && a.ActorUserId == adminId));
    }

    [Fact]
    public async Task SetDefault_TwoRequestsAtOnce_LeaveExactlyOnePrimaryCard()
    {
        int ownerId, firstId, secondId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"def.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var active = await context.CardStatuses.SingleAsync(s => s.Code == CardStatusCodes.Active);
            Card New(string last4) => new()
            {
                User = owner, CardTypeId = 1, CurrencyId = 1, CardStatus = active, Network = CardNetwork.Visa,
                Last4Digits = last4, ExpiresAt = new DateOnly(2030, 12, 31),
            };
            var first = New("0001");
            var second = New("0002");
            context.Cards.AddRange(first, second);
            await context.SaveChangesAsync();
            (ownerId, firstId, secondId) = (owner.Id, first.Id, second.Id);
        }

        async Task SetAsync(int cardId)
        {
            await using var context = database.CreateContext();
            try
            {
                await Service(context, ownerId).SetDefaultAsync(cardId);
            }
            catch (BusinessException exception) when (exception.Message == CardService.Conflict)
            {
                // Drugi zahtjev smije izgubiti, ali ne smije ostaviti dvije primarne
            }
        }

        await Task.WhenAll(SetAsync(firstId), SetAsync(secondId));

        await using var verify = database.CreateContext();
        Assert.Equal(1, await verify.Cards.CountAsync(c => c.UserId == ownerId && c.IsDefault));
    }
}
