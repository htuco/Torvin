using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Requests;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Početna nad bazom u memoriji: šta ulazi u balans, koje kartice i koje transakcije. Prevod upita na SQL Server je u
// DashboardSqlServerTests
public class DashboardServiceTests
{
    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role { get; set; } = AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User owner, User other, User admin)
    {
        public TorvinDbContext Context { get; } = context;
        public User Owner { get; } = owner;
        public User Other { get; } = other;
        public User Admin { get; } = admin;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = owner.Id };

        public CardService Cards => new(Context, CurrentUser, new EmailCodeService(Context), new FakeMessagePublisher(),
            new AuditService(Context, new HttpContextAccessor()), NullLogger<CardService>.Instance);

        public TransactionService Transactions =>
            new(Context, CurrentUser, new FakeMessagePublisher(), new AuditService(Context, new HttpContextAccessor()),
                NullLogger<TransactionService>.Instance);

        public SavingsGoalService Savings =>
            new(Context, CurrentUser, new FakeMessagePublisher(), new AuditService(Context, new HttpContextAccessor()),
                NullLogger<SavingsGoalService>.Instance);

        public BudgetService Budgets => new(Context, CurrentUser, NullLogger<BudgetService>.Instance);

        public DashboardService Service => new(Context, CurrentUser, Cards, Transactions, Savings, Budgets);

        public void ActAs(User user, string role = AppRoles.User)
        {
            CurrentUser.UserId = user.Id;
            CurrentUser.Role = role;
        }
    }

    private static async Task<Fixture> NewFixtureAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "drugi", AppRoles.User);
        var admin = await TestUsers.AddAsync(context, "admin", AppRoles.Admin);
        return new Fixture(context, owner, other, admin);
    }

    private static Task SendAsync(Fixture fixture, Card from, User to, decimal amount) =>
        fixture.Transactions.CreateAsync(new TransactionInsertRequest { FromCardId = from.Id, ToUserId = to.Id, Amount = amount });

    [Fact]
    public async Task UserWithoutCards_GetsEmptyDashboard()
    {
        var fixture = await NewFixtureAsync();

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.Empty(dashboard.Balances);
        Assert.Empty(dashboard.Cards);
        Assert.Empty(dashboard.RecentTransactions);
    }

    [Fact]
    public async Task Balances_SumEveryCardPerCurrency_WithDefaultCardCurrencyFirst()
    {
        var fixture = await NewFixtureAsync();
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 100m, last4: "1111");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 30m, CardStatusCodes.Lost, last4: "2222");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 0m, CardStatusCodes.Closed, last4: "3333");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 20m, CardStatusCodes.Stolen, CurrencyCodes.EUR, last4: "4444");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 5m, currencyCode: CurrencyCodes.EUR, isDefault: true, last4: "5555");

        var dashboard = await fixture.Service.GetMineAsync();

        // Novac na izgubljenoj i ukradenoj kartici ostaje u zbiru (odluka Hamze), a EUR je prvi zbog podrazumijevane
        Assert.Equal([(CurrencyCodes.EUR, 25m), (CurrencyCodes.BAM, 130m)],
            dashboard.Balances.Select(b => (b.CurrencyCode, b.Total)));
    }

    [Fact]
    public async Task Balances_WithoutDefaultCard_AreOrderedByCurrencyCode()
    {
        var fixture = await NewFixtureAsync();
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 7m, currencyCode: CurrencyCodes.USD, last4: "1111");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 3m, currencyCode: CurrencyCodes.EUR, last4: "2222");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 9m, last4: "3333");

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.Equal([CurrencyCodes.BAM, CurrencyCodes.EUR, CurrencyCodes.USD], dashboard.Balances.Select(b => b.CurrencyCode));
    }

    [Fact]
    public async Task Cards_AreOpenOnly_WithDefaultFirst_ThenNewest()
    {
        var fixture = await NewFixtureAsync();
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 10m, isDefault: true, last4: "1111");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 10m, last4: "2222");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 10m, CardStatusCodes.Blocked, last4: "3333");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 0m, CardStatusCodes.Pending, last4: "4444");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 10m, CardStatusCodes.Lost, last4: "5555");
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 0m, CardStatusCodes.Closed, last4: "6666");

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.Equal(["1111", "4444", "3333", "2222"], dashboard.Cards.Select(c => c.Last4Digits));
    }

    [Fact]
    public async Task Cards_AreAtMostMaxOpenCards()
    {
        var fixture = await NewFixtureAsync();
        for (var i = 0; i <= CardService.MaxOpenCards; i++)
        {
            await TestCards.AddAsync(fixture.Context, fixture.Owner, 0m, last4: $"000{i}");
        }

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.Equal(CardService.MaxOpenCards, dashboard.Cards.Count);
    }

    [Fact]
    public async Task RecentTransactions_AreFiveNewest_FromMyView()
    {
        var fixture = await NewFixtureAsync();
        var mine = await TestCards.AddAsync(fixture.Context, fixture.Owner, 1000m, isDefault: true, last4: "1111");
        var theirs = await TestCards.AddAsync(fixture.Context, fixture.Other, 1000m, isDefault: true, last4: "2222");
        for (var amount = 1; amount <= 6; amount++)
        {
            await SendAsync(fixture, mine, fixture.Other, amount);
        }

        fixture.ActAs(fixture.Other);
        await SendAsync(fixture, theirs, fixture.Owner, 7m);
        fixture.ActAs(fixture.Owner);

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.Equal([7m, 6m, 5m, 4m, 3m], dashboard.RecentTransactions.Select(t => t.Amount));
        Assert.Equal(TransactionDirection.Received, dashboard.RecentTransactions[0].Direction);
        Assert.All(dashboard.RecentTransactions.Skip(1), t => Assert.Equal(TransactionDirection.Sent, t.Direction));
    }

    [Fact]
    public async Task OtherUsersCardsAndTransactions_AreNotVisible()
    {
        var fixture = await NewFixtureAsync();
        var third = await TestUsers.AddAsync(fixture.Context, "treci", AppRoles.User);
        var theirs = await TestCards.AddAsync(fixture.Context, fixture.Other, 500m, isDefault: true, last4: "2222");
        await TestCards.AddAsync(fixture.Context, fixture.Other, 40m, currencyCode: CurrencyCodes.USD, last4: "3333");
        await TestCards.AddAsync(fixture.Context, third, 0m, isDefault: true, last4: "4444");
        fixture.ActAs(fixture.Other);
        await SendAsync(fixture, theirs, third, 50m);
        fixture.ActAs(fixture.Owner);

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.Empty(dashboard.Balances);
        Assert.Empty(dashboard.Cards);
        Assert.Empty(dashboard.RecentTransactions);
    }

    [Fact]
    public async Task CardBlockedByAdmin_IsMarked()
    {
        var fixture = await NewFixtureAsync();
        var card = await TestCards.AddAsync(fixture.Context, fixture.Owner, 10m, isDefault: true);
        var blockedId = await fixture.Context.CardStatuses.Where(s => s.Code == CardStatusCodes.Blocked)
            .Select(s => s.Id).SingleAsync();
        fixture.ActAs(fixture.Admin, AppRoles.Admin);
        await fixture.Cards.ChangeStatusAsync(card.Id,
            new CardStatusChangeRequest { CardStatusId = blockedId, Reason = "Sumnjiva aktivnost." });
        fixture.ActAs(fixture.Owner);

        var dashboard = await fixture.Service.GetMineAsync();

        Assert.True(Assert.Single(dashboard.Cards).IsBlockedByAdmin);
    }

    [Fact]
    public async Task TopSavingsGoal_IsMyActiveGoalClosestToTarget_OrNull()
    {
        var fixture = await NewFixtureAsync();
        Assert.Null((await fixture.Service.GetMineAsync()).TopSavingsGoal);

        var bamId = await fixture.Context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync();
        fixture.Context.SavingsGoals.AddRange(
            new SavingsGoal { UserId = fixture.Owner.Id, CurrencyId = bamId, Name = "Auto", TargetAmount = 2000m, CurrentAmount = 1240m },
            new SavingsGoal { UserId = fixture.Owner.Id, CurrencyId = bamId, Name = "Kino", TargetAmount = 50m, CurrentAmount = 10m },
            new SavingsGoal
            {
                UserId = fixture.Owner.Id, CurrencyId = bamId, Name = "Dostignut", TargetAmount = 10m, CurrentAmount = 10m,
                AchievedAt = DateTime.UtcNow,
            },
            new SavingsGoal { UserId = fixture.Other.Id, CurrencyId = bamId, Name = "Tuđi", TargetAmount = 10m, CurrentAmount = 9m });
        await fixture.Context.SaveChangesAsync();

        var goal = (await fixture.Service.GetMineAsync()).TopSavingsGoal;

        Assert.Equal("Auto", goal?.Name);
        Assert.Equal(62, goal?.Percent);
    }

    // Budžet tekućeg mjeseca u valuti podrazumijevane kartice; drugi mjesec i druga valuta se ne vide
    [Fact]
    public async Task MonthBudget_IsCurrentMonthInDefaultCardCurrency_OrNull()
    {
        var fixture = await NewFixtureAsync();
        Assert.Null((await fixture.Service.GetMineAsync()).MonthBudget);

        var card = await TestCards.AddAsync(fixture.Context, fixture.Owner, 100m, currencyCode: CurrencyCodes.EUR, isDefault: true);
        await TestCards.AddAsync(fixture.Context, fixture.Owner, 100m, last4: "1111");
        var bamId = await fixture.Context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync();
        var (year, month) = BudgetMath.MonthOf(DateTime.UtcNow);
        fixture.Context.Budgets.Add(new Budget
        {
            UserId = fixture.Owner.Id, TransactionCategoryId = 1, CurrencyId = bamId, Year = year, Month = month, LimitAmount = 300m,
        });
        await fixture.Context.SaveChangesAsync();
        Assert.Null((await fixture.Service.GetMineAsync()).MonthBudget);

        fixture.Context.Budgets.AddRange(
            new Budget
            {
                UserId = fixture.Owner.Id, TransactionCategoryId = 1, CurrencyId = card.CurrencyId, Year = year, Month = month,
                LimitAmount = 400m,
            },
            new Budget
            {
                UserId = fixture.Owner.Id, TransactionCategoryId = 2, CurrencyId = card.CurrencyId, Year = year - 1, Month = month,
                LimitAmount = 900m,
            });
        await fixture.Context.SaveChangesAsync();

        var budget = (await fixture.Service.GetMineAsync()).MonthBudget;

        Assert.Equal((CurrencyCodes.EUR, year, month, 400m, 0m, BudgetState.Ok),
            (budget?.CurrencyCode, budget?.Year, budget?.Month, budget?.LimitAmount, budget?.SpentAmount, budget?.State));
    }
}
