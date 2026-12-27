using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Historija kartice spaja transakcije i štednju u bazi, pa se redoslijed, stranice i zbir provjeravaju nad SQL Serverom
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class CardMovementsSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static TransactionService Service(TorvinDbContext context, int userId) =>
        new(context, new FixedCurrentUser(userId), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

    private static DateTime DaysAgo(int days) => DateTime.UtcNow.AddDays(-days);

    private static decimal Signed(CardMovementResponse movement) => movement switch
    {
        { Savings: { } s } => s.Type == SavingsMovementType.Deposit ? -s.Amount : s.Amount,
        { Transaction: { } t } => t.Direction == TransactionDirection.Sent ? -t.Amount : t.Amount,
        _ => throw new InvalidOperationException("Prazan red historije."),
    };

    // Balans 1000 na početku, pa šest promjena i jedna neuspjela; cilj "Ljetovanje" je na kraju obrisan
    private async Task<(int UserId, int CardId, int ActiveGoalId)> HistoryAsync()
    {
        await using var context = database.CreateContext();
        var user = await TestUsers.AddAsync(context, $"mvm.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var other = await TestUsers.AddAsync(context, $"mvo.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var card = await TestCards.AddAsync(context, user, 1000m, last4: "6101");
        var second = await TestCards.AddAsync(context, user, 0m, last4: "6102");
        var theirs = await TestCards.AddAsync(context, other, 0m, last4: "6103");
        SavingsGoal Goal(string name) => new() { UserId = user.Id, CurrencyId = card.CurrencyId, Name = name, TargetAmount = 500m };
        var (active, deleted) = (Goal("Auto"), Goal("Ljetovanje"));
        context.SavingsGoals.AddRange(active, deleted);
        SavingsMovement Move(SavingsGoal goal, Card from, SavingsMovementType type, decimal amount, int daysAgo) =>
            new() { SavingsGoal = goal, CardId = from.Id, Type = type, Amount = amount, CreatedAt = DaysAgo(daysAgo) };

        await TestTransactions.AddAsync(context, theirs, card, 200m, createdAt: DaysAgo(9));
        context.SavingsMovements.Add(Move(active, card, SavingsMovementType.Deposit, 100m, 8));
        await TestTransactions.AddAsync(context, card, theirs, 50m, createdAt: DaysAgo(7));
        await TestTransactions.AddAsync(context, card, theirs, 75m, statusCode: TransactionStatusCodes.Failed, createdAt: DaysAgo(6));
        context.SavingsMovements.Add(Move(deleted, card, SavingsMovementType.Deposit, 40m, 5));
        context.SavingsMovements.Add(Move(active, card, SavingsMovementType.Withdrawal, 30m, 4));
        await TestTransactions.AddAsync(context, card, second, 10m, TransactionTypeCodes.OwnCardTransfer, createdAt: DaysAgo(3));
        // Druga kartica nije u historiji ove
        context.SavingsMovements.Add(Move(active, second, SavingsMovementType.Deposit, 5m, 2));
        await context.SaveChangesAsync();
        await using var deleter = database.CreateContext();
        deleter.SavingsGoals.Remove(await deleter.SavingsGoals.SingleAsync(g => g.Id == deleted.Id));
        await deleter.SaveChangesAsync();
        return (user.Id, card.Id, active.Id);
    }

    [Fact]
    public async Task Movements_AreMergedNewestFirst_AndDeletedGoalHasNameWithoutId()
    {
        var (userId, cardId, goalId) = await HistoryAsync();
        await using var context = database.CreateContext();

        var page = await Service(context, userId).GetCardMovementsAsync(cardId, new BaseSearchObject());

        Assert.Equal(7, page.TotalCount);
        Assert.Equal([-10m, 30m, -40m, -75m, -50m, -100m, 200m], page.Items.Select(Signed));
        Assert.All(page.Items, m => Assert.True(m.Transaction is null != m.Savings is null));

        // Obrisan cilj ima naziv, ali se ne može otvoriti
        Assert.Equal((goalId, "Auto", CurrencyCodes.BAM), (page.Items[1].Savings!.SavingsGoalId, page.Items[1].Savings!.GoalName,
            page.Items[1].Savings!.CurrencyCode));
        Assert.Equal((null, "Ljetovanje"), (page.Items[2].Savings!.SavingsGoalId, page.Items[2].Savings!.GoalName));
    }

    // Balans mijenjaju pravi servisi, pa historija mora objasniti svaku promjenu do u fening
    [Fact]
    public async Task SumOfMovements_IsTheBalanceChange()
    {
        int userId, otherId, cardId, secondId, goalId;
        await using (var setup = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(setup, $"mvb.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var other = await TestUsers.AddAsync(setup, $"mvr.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var card = await TestCards.AddAsync(setup, user, 1000m, last4: "6201");
            var second = await TestCards.AddAsync(setup, user, 0m, last4: "6202");
            await TestCards.AddAsync(setup, other, 0m, last4: "6203");
            var goal = new SavingsGoal { UserId = user.Id, CurrencyId = card.CurrencyId, Name = "Auto", TargetAmount = 500m };
            setup.SavingsGoals.Add(goal);
            await setup.SaveChangesAsync();
            (userId, otherId, cardId, secondId, goalId) = (user.Id, other.Id, card.Id, second.Id, goal.Id);
        }

        await using var context = database.CreateContext();
        var service = Service(context, userId);
        var savings = new SavingsGoalService(context, new FixedCurrentUser(userId), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<SavingsGoalService>.Instance);
        await service.CreateAsync(new TransactionInsertRequest { FromCardId = cardId, ToUserId = otherId, Amount = 40.25m });
        await savings.DepositAsync(goalId, new SavingsMoveRequest { CardId = cardId, Amount = 100.5m });
        await savings.WithdrawAsync(goalId, new SavingsMoveRequest { CardId = cardId, Amount = 30m });
        await service.MoveBalanceAsync(cardId, new CardBalanceMoveRequest { ToCardId = secondId, Amount = 12.34m });
        await service.TopUpAsync(cardId, new CardTopUpRequest { Amount = 7m, Reason = "Uplata na šalteru" });

        var page = await service.GetCardMovementsAsync(cardId, new BaseSearchObject());
        var balance = await context.Cards.AsNoTracking().Where(c => c.Id == cardId).Select(c => c.Balance).SingleAsync();

        Assert.Equal(5, page.TotalCount);
        Assert.Equal(883.91m, balance);
        Assert.Equal(balance - 1000m, page.Items.Sum(Signed));
    }

    [Fact]
    public async Task Pages_DoNotOverlap_AndSearchCoversBothSources()
    {
        var (userId, cardId, _) = await HistoryAsync();
        await using var context = database.CreateContext();
        var service = Service(context, userId);

        var first = await service.GetCardMovementsAsync(cardId, new BaseSearchObject { Page = 1, PageSize = 3 });
        var second = await service.GetCardMovementsAsync(cardId, new BaseSearchObject { Page = 2, PageSize = 3 });
        var third = await service.GetCardMovementsAsync(cardId, new BaseSearchObject { Page = 3, PageSize = 3 });
        var search = await service.GetCardMovementsAsync(cardId, new BaseSearchObject { Fts = "Auto" });

        Assert.Equal([-10m, 30m, -40m, -75m, -50m, -100m, 200m],
            first.Items.Concat(second.Items).Concat(third.Items).Select(Signed));
        Assert.Equal(7, second.TotalCount);
        Assert.Equal([30m, -100m], search.Items.Select(Signed));
    }

    [Fact]
    public async Task ForeignCard_IsNotFound()
    {
        var (_, cardId, _) = await HistoryAsync();
        var (otherId, _, _) = await HistoryAsync();
        await using var context = database.CreateContext();

        await Assert.ThrowsAsync<NotFoundException>(
            () => Service(context, otherId).GetCardMovementsAsync(cardId, new BaseSearchObject()));
    }
}
