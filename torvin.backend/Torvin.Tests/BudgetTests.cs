extern alias worker;

using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.SearchObjects;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using worker::Torvin.Worker.Budgets;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Budžet nad bazom u memoriji: pravila (BudgetMath), pregled mjeseca (BudgetService), kategorija transakcije
// (TransactionService.SetCategoryAsync) i upozorenja u Workeru (BudgetChecker). Mjesec je fiksan (mart 2026), pa test ne
// zavisi od današnjeg datuma
public class BudgetTests
{
    private const int Hrana = 1;
    private const int Zabava = 4;
    private const int Year = 2026;
    private const int Month = 3;

    // Sredina mjeseca po lokalnom vremenu, daleko od granica
    private static readonly DateTime InMonth = new(Year, Month, 15, 10, 0, 0, DateTimeKind.Utc);

    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User owner, User other, Card card, Card ownSecondCard, Card otherCard)
    {
        public TorvinDbContext Context { get; } = context;
        public User Owner { get; } = owner;
        public User Other { get; } = other;
        public Card Card { get; } = card;
        public Card OwnSecondCard { get; } = ownSecondCard;
        public Card OtherCard { get; } = otherCard;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = owner.Id };
        public FakeMessagePublisher Publisher { get; } = new();

        public BudgetService Budgets => new(Context, CurrentUser, NullLogger<BudgetService>.Instance);

        public TransactionService Transactions => new(Context, CurrentUser, Publisher,
            new AuditService(Context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

        public BudgetChecker Checker => new(Context, NullLogger<BudgetChecker>.Instance);

        public async Task<Budget> BudgetAsync(decimal limit, int category = Hrana, int month = Month)
        {
            var budget = new Budget
            {
                UserId = Owner.Id, TransactionCategoryId = category, CurrencyId = Card.CurrencyId, Year = Year,
                Month = month, LimitAmount = limit,
            };
            Context.Budgets.Add(budget);
            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
            return budget;
        }

        // Moj trošak u kategoriji, knjižen u mjesecu budžeta
        public async Task<Transaction> SpendAsync(decimal amount, int? category = Hrana, DateTime? at = null,
            string type = TransactionTypeCodes.Transfer, Card? to = null, Card? from = null)
        {
            var transaction = await TestTransactions.AddAsync(Context, from ?? Card, to ?? OtherCard, amount, type,
                createdAt: at ?? InMonth);
            transaction.TransactionCategoryId = category;
            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
            return transaction;
        }

        public async Task<List<Notification>> CheckAsync(Transaction transaction, Guid? messageId = null)
        {
            Context.ChangeTracker.Clear();
            Assert.True(await Checker.CheckAsync(transaction.Id, messageId ?? Guid.NewGuid(), default));
            return await Context.Notifications.AsNoTracking().OrderBy(n => n.Id).ToListAsync();
        }
    }

    private static async Task<Fixture> FixtureAsync()
    {
        var context = await NewContextAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "drugi", AppRoles.User);
        var card = await TestCards.AddAsync(context, owner, 5000m, isDefault: true, last4: "3020");
        var second = await TestCards.AddAsync(context, owner, 0m, last4: "1111");
        var otherCard = await TestCards.AddAsync(context, other, 0m, last4: "8241");
        context.ChangeTracker.Clear();
        return new Fixture(context, owner, other, card, second, otherCard);
    }

    private static BudgetSearchObject March => new() { Month = $"{Year}-{Month:00}" };

    // ---------- BudgetMath

    [Theory]
    [InlineData(79.99, BudgetState.Ok)]
    [InlineData(80, BudgetState.Near)]
    [InlineData(100, BudgetState.Near)]
    [InlineData(100.01, BudgetState.Over)]
    public void StateOf_UsesNearPercentAndLimit(decimal spent, BudgetState state) =>
        Assert.Equal(state, BudgetMath.StateOf(spent, 100m));

    [Fact]
    public void Percent_IsFloored_AndCanPass100() =>
        Assert.Equal((79, 120), (BudgetMath.Percent(79.99m, 100m), BudgetMath.Percent(120.5m, 100m)));

    // Mjesec je lokalni: mart počinje 28. februara u 23:00 UTC (zimsko vrijeme), a završava 31. marta u 22:00 UTC (ljetno)
    [Fact]
    public void MonthRange_IsLocalCalendarMonth()
    {
        var (from, to) = BudgetMath.MonthRangeUtc(2026, 3);

        Assert.Equal(new DateTime(2026, 2, 28, 23, 0, 0, DateTimeKind.Utc), from);
        Assert.Equal(new DateTime(2026, 3, 31, 22, 0, 0, DateTimeKind.Utc), to);
        Assert.Equal((2026, 4), BudgetMath.MonthOf(new DateTime(2026, 3, 31, 22, 30, 0, DateTimeKind.Utc)));
    }

    // ---------- BudgetService

    [Fact]
    public async Task List_CountsOnlyMyCompletedSpending_InMonthCategoryAndCurrency()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(500m);
        await f.SpendAsync(300m);
        await f.SpendAsync(110m);
        await f.SpendAsync(40m, category: Zabava);
        await f.SpendAsync(50m, at: InMonth.AddMonths(1));
        await f.SpendAsync(60m, type: TransactionTypeCodes.OwnCardTransfer, to: f.OwnSecondCard);
        await f.SpendAsync(60m, type: TransactionTypeCodes.TopUp, to: f.OwnSecondCard);
        await f.SpendAsync(70m, from: f.OtherCard, to: f.Card);
        var reversed = await TestTransactions.AddAsync(f.Context, f.Card, f.OtherCard, 80m,
            statusCode: TransactionStatusCodes.Reversed, createdAt: InMonth);
        reversed.TransactionCategoryId = Hrana;
        await f.Context.SaveChangesAsync();

        var budget = (await f.Budgets.GetMineAsync(March)).Items.Single();

        Assert.Equal((410m, 90m, 82, BudgetState.Near), (budget.SpentAmount, budget.RemainingAmount, budget.Percent,
            budget.State));
    }

    [Fact]
    public async Task List_NewestBudgetFirst()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(500m);
        await f.BudgetAsync(500m, category: Zabava);

        var names = (await f.Budgets.GetMineAsync(March)).Items.Select(b => b.TransactionCategoryName).ToList();

        // Abecedno bi Hrana bila prva
        Assert.Equal(["Zabava", "Hrana"], names);
    }

    // Kartica "Budžet" na Početnoj: zbir limita i potrošnje budžeta mjeseca u jednoj valuti, a stanje iz zbira
    [Fact]
    public async Task MonthTotal_SumsBudgetsInCurrencyAndMonth_StateFromTotal()
    {
        var f = await FixtureAsync();
        Assert.Null(await f.Budgets.GetMineMonthTotalAsync(CurrencyCodes.BAM, Year, Month));

        await f.BudgetAsync(500m);
        await f.BudgetAsync(500m, category: Zabava);
        await f.BudgetAsync(900m, month: Month + 1);
        var eurId = await f.Context.Currencies.Where(c => c.Code == CurrencyCodes.EUR).Select(c => c.Id).SingleAsync();
        f.Context.Budgets.AddRange(
            new Budget { UserId = f.Owner.Id, TransactionCategoryId = 2, CurrencyId = eurId, Year = Year, Month = Month, LimitAmount = 100m },
            new Budget { UserId = f.Other.Id, TransactionCategoryId = Hrana, CurrencyId = f.Card.CurrencyId, Year = Year, Month = Month, LimitAmount = 100m });
        await f.Context.SaveChangesAsync();
        await f.SpendAsync(300m);
        await f.SpendAsync(510m, category: Zabava);

        var total = await f.Budgets.GetMineMonthTotalAsync(CurrencyCodes.BAM, Year, Month);

        Assert.Equal((CurrencyCodes.BAM, 1000m, 810m, 81, BudgetState.Near),
            (total?.CurrencyCode, total?.LimitAmount, total?.SpentAmount, total?.Percent, total?.State));
    }

    [Fact]
    public async Task Create_SecondBudgetForSameCategoryAndMonth_IsRejected()
    {
        var f = await FixtureAsync();
        var request = new Model.Requests.BudgetInsertRequest
        {
            TransactionCategoryId = Hrana, CurrencyId = f.Card.CurrencyId, Year = Year, Month = Month, LimitAmount = 400m,
        };

        var created = await f.Budgets.CreateAsync(request);
        var exception = await Assert.ThrowsAsync<ValidationException>(() => f.Budgets.CreateAsync(request));

        Assert.Equal((BudgetState.Ok, 0m), (created.State, created.SpentAmount));
        Assert.Equal(BudgetService.Duplicate, exception.Errors["transactionCategoryId"].Single());
    }

    [Fact]
    public async Task Update_NewLimit_ClearsWarning()
    {
        var f = await FixtureAsync();
        var budget = await f.BudgetAsync(500m);
        await f.SpendAsync(450m);
        var stored = await f.Context.Budgets.SingleAsync();
        stored.WarnedState = BudgetState.Near;
        await f.Context.SaveChangesAsync();
        f.Context.ChangeTracker.Clear();

        var updated = await f.Budgets.UpdateAsync(budget.Id, new() { LimitAmount = 1000m });

        Assert.Equal((BudgetState.Ok, 45), (updated.State, updated.Percent));
        Assert.Null((await f.Context.Budgets.AsNoTracking().SingleAsync()).WarnedState);
    }

    [Fact]
    public async Task ForeignBudget_IsNotFound_AndDeleteIsSoft()
    {
        var f = await FixtureAsync();
        var budget = await f.BudgetAsync(500m);
        f.CurrentUser.UserId = f.Other.Id;

        await Assert.ThrowsAsync<NotFoundException>(() => f.Budgets.GetMineByIdAsync(budget.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => f.Budgets.DeleteAsync(budget.Id));

        f.CurrentUser.UserId = f.Owner.Id;
        await f.Budgets.DeleteAsync(budget.Id);
        Assert.Empty((await f.Budgets.GetMineAsync(March)).Items);
        Assert.True(await f.Context.Budgets.IgnoreQueryFilters().AnyAsync(b => b.Id == budget.Id && b.IsDeleted));
    }

    [Fact]
    public async Task List_InvalidMonthFormat_IsRejected()
    {
        var f = await FixtureAsync();

        var exception = await Assert.ThrowsAsync<ValidationException>(() =>
            f.Budgets.GetMineAsync(new BudgetSearchObject { Month = "2026-13" }));

        Assert.Equal(BudgetService.MonthFormat, exception.Errors["month"].Single());
    }

    // ---------- Kategorija transakcije

    [Fact]
    public async Task SetCategory_BySender_SavesAndAsksForBudgetCheck()
    {
        var f = await FixtureAsync();
        var transaction = await f.SpendAsync(30m, category: null, type: TransactionTypeCodes.MoneyRequest);

        var response = await f.Transactions.SetCategoryAsync(transaction.Id, new() { TransactionCategoryId = Zabava });
        var cleared = await f.Transactions.SetCategoryAsync(transaction.Id, new() { TransactionCategoryId = null });

        Assert.Equal("Zabava", response.TransactionCategoryName);
        Assert.Null(cleared.TransactionCategoryId);
        var message = Assert.Single(f.Publisher.Published);
        Assert.Equal(QueueNames.TransactionCategorized, message.Queue);
        Assert.Equal(transaction.Id, ((TransactionCategorized)message.Message).TransactionId);
    }

    [Fact]
    public async Task SetCategory_ReceiverForeignOwnTransferAndUnknownCategory_AreRejected()
    {
        var f = await FixtureAsync();
        var received = await f.SpendAsync(30m, from: f.OtherCard, to: f.Card);
        var own = await f.SpendAsync(30m, category: null, type: TransactionTypeCodes.OwnCardTransfer, to: f.OwnSecondCard);
        var sent = await f.SpendAsync(30m, category: null);
        var foreign = await TestTransactions.AddAsync(f.Context, f.OtherCard, f.OtherCard, 5m);

        await Assert.ThrowsAsync<ForbiddenException>(() =>
            f.Transactions.SetCategoryAsync(received.Id, new() { TransactionCategoryId = Hrana }));
        await Assert.ThrowsAsync<NotFoundException>(() =>
            f.Transactions.SetCategoryAsync(foreign.Id, new() { TransactionCategoryId = Hrana }));
        var ownTransfer = await Assert.ThrowsAsync<BusinessException>(() =>
            f.Transactions.SetCategoryAsync(own.Id, new() { TransactionCategoryId = Hrana }));
        var unknown = await Assert.ThrowsAsync<ValidationException>(() =>
            f.Transactions.SetCategoryAsync(sent.Id, new() { TransactionCategoryId = 999 }));

        Assert.Equal(TransactionService.CategoryOnlyForPayments, ownTransfer.Message);
        Assert.Equal(TransactionService.CategoryMissing, unknown.Errors["transactionCategoryId"].Single());
        Assert.Empty(f.Publisher.Published);
    }

    // ---------- Upozorenja (Worker)

    // 79 % → 81 %: jedno upozorenje "blizu". Sljedeća transakcija u istom stanju ne daje novo
    [Fact]
    public async Task CrossingNear_WarnsOnce()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        var first = await f.SpendAsync(79m);
        Assert.Empty(await f.CheckAsync(first));

        var second = await f.SpendAsync(2m);
        var afterSecond = await f.CheckAsync(second);
        var third = await f.SpendAsync(5m);
        var afterThird = await f.CheckAsync(third);

        var warning = Assert.Single(afterSecond);
        Assert.Equal((f.Owner.Id, NotificationType.BudgetWarning, "Budžet skoro potrošen"),
            (warning.UserId, warning.Type, warning.Title));
        Assert.Equal("Potrošili ste 81 % budžeta za kategoriju Hrana (03/2026): 81,00 BAM od 100,00 BAM.", warning.Message);
        Assert.Single(afterThird);
        Assert.Equal(BudgetState.Near, (await f.Context.Budgets.AsNoTracking().SingleAsync()).WarnedState);
    }

    // Ok → Over jednom transakcijom: samo "prekoračen". Pa iz Near u Over: novo upozorenje
    [Fact]
    public async Task CrossingOver_WarnsOnce_EvenWhenSkippingNear()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        var big = await f.SpendAsync(150m);

        var notifications = await f.CheckAsync(big);

        Assert.Equal(["Budžet prekoračen"], notifications.Select(n => n.Title));
        Assert.Equal(BudgetState.Over, (await f.Context.Budgets.AsNoTracking().SingleAsync()).WarnedState);
    }

    [Fact]
    public async Task NearThenOver_GivesTwoWarnings()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        await f.CheckAsync(await f.SpendAsync(85m));

        var notifications = await f.CheckAsync(await f.SpendAsync(20m));

        Assert.Equal(["Budžet skoro potrošen", "Budžet prekoračen"], notifications.Select(n => n.Title));
    }

    // Novi mjesec je nov budžet bez zapamćenog upozorenja
    [Fact]
    public async Task NewMonth_StartsWithoutWarning()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        await f.BudgetAsync(100m, month: Month + 1);
        await f.CheckAsync(await f.SpendAsync(90m));

        var notifications = await f.CheckAsync(await f.SpendAsync(90m, at: InMonth.AddMonths(1)));

        Assert.Equal(2, notifications.Count);
        Assert.Equal([BudgetState.Near, BudgetState.Near],
            await f.Context.Budgets.AsNoTracking().OrderBy(b => b.Month).Select(b => b.WarnedState!.Value).ToListAsync());
    }

    [Fact]
    public async Task SameMessageTwice_WarnsOnce()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        var transaction = await f.SpendAsync(90m);
        var messageId = Guid.NewGuid();

        await f.CheckAsync(transaction, messageId);
        var notifications = await f.CheckAsync(transaction, messageId);

        Assert.Single(notifications);
    }

    [Fact]
    public async Task NoBudgetOrNoCategory_IsAcknowledged_AndMissingTransactionIsNot()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);

        Assert.Empty(await f.CheckAsync(await f.SpendAsync(500m, category: Zabava)));
        Assert.Empty(await f.CheckAsync(await f.SpendAsync(500m, category: null)));
        Assert.False(await f.Checker.CheckAsync(9999, Guid.NewGuid(), default));
    }

    // Isti TransactionCompleted čitaju notifikacije o prenosu i budžet. Bez obzira na redoslijed obje strane dobijaju
    // obavijest o prenosu, a pošiljalac i upozorenje
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task SameTransactionCompleted_ThroughBothHandlers_GivesAllNotifications(bool budgetFirst)
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        var transaction = await f.SpendAsync(90m);
        var message = new TransactionCompleted(Guid.NewGuid(), transaction.Id, f.Owner.Id, f.Other.Id, 90m,
            CurrencyCodes.BAM, Hrana, transaction.CreatedAt);
        var body = Body(message);

        if (budgetFirst)
        {
            await f.CheckAsync(transaction, message.MessageId);
        }

        Assert.True(await TransactionHandler(f.Context).HandleAsync(body, "id", default));
        if (!budgetFirst)
        {
            await f.CheckAsync(transaction, message.MessageId);
        }

        var titles = await f.Context.Notifications.AsNoTracking().OrderBy(n => n.Title)
            .Select(n => new { n.UserId, n.Title }).ToListAsync();
        Assert.Equal([(f.Owner.Id, "Budžet skoro potrošen"), (f.Other.Id, "Primljena uplata"), (f.Owner.Id, "Uplata poslana")],
            titles.Select(n => (n.UserId, n.Title)));
    }

    // Poništenje spusti potrošnju ispod praga: razina se spušta bez obavijesti, a novi prelaz opet upozorava
    [Fact]
    public async Task SpendingDropsBelowThreshold_LowersLevel_AndNextCrossingWarnsAgain()
    {
        var f = await FixtureAsync();
        await f.BudgetAsync(100m);
        var first = await f.SpendAsync(90m);
        await f.CheckAsync(first);

        var stored = await f.Context.Transactions.SingleAsync(t => t.Id == first.Id);
        stored.TransactionStatusId = await f.Context.TransactionStatuses
            .Where(s => s.Code == TransactionStatusCodes.Reversed).Select(s => s.Id).SingleAsync();
        await f.Context.SaveChangesAsync();
        var afterReversal = await f.CheckAsync(first);
        var lowered = (await f.Context.Budgets.AsNoTracking().SingleAsync()).WarnedState;
        var again = await f.CheckAsync(await f.SpendAsync(85m));

        Assert.Single(afterReversal);
        Assert.Null(lowered);
        Assert.Equal(2, again.Count);
    }
}
