using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Balans po valuti je GroupBy sa zbirom i sortom po podrazumijevanoj kartici. Baza u memoriji ga izvrši u memoriji,
// pa se ovdje provjerava da ga pravi SQL Server prevede
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class DashboardSqlServerTests(SqlServerFixture database)
{
    private sealed class TestCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static DashboardService Service(TorvinDbContext context, int userId)
    {
        var currentUser = new TestCurrentUser(userId);
        var publisher = new FakeMessagePublisher();
        var audit = new AuditService(context, new HttpContextAccessor());
        return new DashboardService(context, currentUser,
            new CardService(context, currentUser, new EmailCodeService(context), publisher, audit,
                NullLogger<CardService>.Instance),
            new TransactionService(context, currentUser, publisher, audit, NullLogger<TransactionService>.Instance),
            new SavingsGoalService(context, currentUser, publisher, audit, NullLogger<SavingsGoalService>.Instance),
            new BudgetService(context, currentUser, NullLogger<BudgetService>.Instance));
    }

    private static async Task<SavingsGoal> AddGoalAsync(TorvinDbContext context, User owner, string name, decimal target,
        decimal saved, DateOnly? deadline = null, bool achieved = false)
    {
        var goal = new SavingsGoal
        {
            UserId = owner.Id,
            Name = name,
            TargetAmount = target,
            CurrentAmount = saved,
            CurrencyId = await context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync(),
            Deadline = deadline,
            AchievedAt = achieved ? DateTime.UtcNow : null,
        };
        context.SavingsGoals.Add(goal);
        await context.SaveChangesAsync();
        return goal;
    }

    [Fact]
    public async Task Balances_AreGroupedAndSummedInDatabase_WithDefaultCardCurrencyFirst()
    {
        int ownerId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"dsh.{Guid.NewGuid():N}"[..30], AppRoles.User);
            ownerId = owner.Id;
            await TestCards.AddAsync(context, owner, 10.25m, last4: "1111");
            await TestCards.AddAsync(context, owner, 4.75m, CardStatusCodes.Lost, last4: "2222");
            await TestCards.AddAsync(context, owner, 7m, currencyCode: CurrencyCodes.USD, last4: "3333");
            await TestCards.AddAsync(context, owner, 5m, currencyCode: CurrencyCodes.EUR, isDefault: true, last4: "4444");
        }

        await using var check = database.CreateContext();
        var dashboard = await Service(check, ownerId).GetMineAsync();

        Assert.Equal([(CurrencyCodes.EUR, 5m), (CurrencyCodes.BAM, 15m), (CurrencyCodes.USD, 7m)],
            dashboard.Balances.Select(b => (b.CurrencyCode, b.Total)));
        Assert.Equal(["4444", "3333", "1111"], dashboard.Cards.Select(c => c.Last4Digits));
    }

    // Udio CurrentAmount / TargetAmount se sortira u SQL-u, pa se provjerava prevod na SQL Server
    [Fact]
    public async Task TopSavingsGoal_IsActiveGoalClosestToTarget_ThenEarlierDeadline()
    {
        int ownerId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"dsg.{Guid.NewGuid():N}"[..30], AppRoles.User);
            ownerId = owner.Id;
            await AddGoalAsync(context, owner, "Dostignut", 100m, 100m, achieved: true);
            await AddGoalAsync(context, owner, "Auto", 2000m, 1240m);
            await AddGoalAsync(context, owner, "Bez roka", 100m, 70m);
            await AddGoalAsync(context, owner, "Ljeto", 1000m, 700m, new DateOnly(2027, 6, 1));
            await AddGoalAsync(context, owner, "Ranije", 10m, 7m, new DateOnly(2027, 3, 1));
        }

        await using var check = database.CreateContext();
        var dashboard = await Service(check, ownerId).GetMineAsync();

        Assert.Equal("Ranije", dashboard.TopSavingsGoal?.Name);
        Assert.Equal(70, dashboard.TopSavingsGoal?.Percent);
    }

    // Zbir budžeta: filter po kodu valute i GroupBy potrošnje moraju se prevesti. Mjesec je fiksan (mart 2026)
    [Fact]
    public async Task MonthBudget_SumsLimitAndSpending_InCurrencyAndMonth()
    {
        int ownerId;
        await using (var context = database.CreateContext())
        {
            var owner = await TestUsers.AddAsync(context, $"dsb.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var other = await TestUsers.AddAsync(context, $"dsc.{Guid.NewGuid():N}"[..30], AppRoles.User);
            ownerId = owner.Id;
            var card = await TestCards.AddAsync(context, owner, 1000m, isDefault: true);
            var otherCard = await TestCards.AddAsync(context, other, 0m);
            context.Budgets.AddRange(
                new Budget { UserId = owner.Id, TransactionCategoryId = 1, CurrencyId = card.CurrencyId, Year = 2026, Month = 3, LimitAmount = 200m },
                new Budget { UserId = owner.Id, TransactionCategoryId = 4, CurrencyId = card.CurrencyId, Year = 2026, Month = 3, LimitAmount = 300m });
            var spent = await TestTransactions.AddAsync(context, card, otherCard, 450m,
                createdAt: new DateTime(2026, 3, 15, 10, 0, 0, DateTimeKind.Utc));
            spent.TransactionCategoryId = 4;
            await context.SaveChangesAsync();
        }

        await using var check = database.CreateContext();
        var currentUser = new TestCurrentUser(ownerId);
        var total = await new BudgetService(check, currentUser, NullLogger<BudgetService>.Instance)
            .GetMineMonthTotalAsync(CurrencyCodes.BAM, 2026, 3);

        Assert.Equal((500m, 450m, 90, Model.Enums.BudgetState.Near),
            (total?.LimitAmount, total?.SpentAmount, total?.Percent, total?.State));
    }
}
