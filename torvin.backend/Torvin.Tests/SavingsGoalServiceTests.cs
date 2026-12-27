using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Model.Validation;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StandingOrders;

namespace Torvin.Tests;

// Ciljevi štednje nad bazom u memoriji: CRUD, uplata i povlačenje, napredak i prvo dostizanje cilja.
// Istovremenost je u SavingsGoalSqlServerTests
public class SavingsGoalServiceTests
{
    private static DateOnly Today => NextRunCalculator.LocalDate(DateTime.UtcNow);

    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User owner, User other, Card card, Card eurCard,
        Card blockedCard, int bamId)
    {
        public TorvinDbContext Context { get; } = context;
        public User Owner { get; } = owner;
        public User Other { get; } = other;
        public Card Card { get; } = card;
        public Card EurCard { get; } = eurCard;
        public Card BlockedCard { get; } = blockedCard;
        public int BamId { get; } = bamId;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = owner.Id };
        public FakeMessagePublisher Publisher { get; } = new();

        public SavingsGoalService Service =>
            new(Context, CurrentUser, Publisher, new AuditService(Context, new HttpContextAccessor()),
                NullLogger<SavingsGoalService>.Instance);

        public IEnumerable<SavingsGoalReached> Reached => Publisher.Published.Select(p => p.Message).OfType<SavingsGoalReached>();

        public async Task<int> CreateAsync(decimal target = 1000m, DateOnly? deadline = null)
        {
            var goal = await Service.CreateAsync(new()
            {
                Name = "  Auto  ", TargetAmount = target, CurrencyId = BamId, Deadline = deadline,
            });
            return goal.Id;
        }

        public Task<decimal> CardBalanceAsync(Card card) =>
            Context.Cards.AsNoTracking().Where(c => c.Id == card.Id).Select(c => c.Balance).SingleAsync();

        public SavingsMoveRequest Move(decimal amount, Card? card = null) => new() { CardId = (card ?? Card).Id, Amount = amount };
    }

    private static async Task<Fixture> FixtureAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "drugi", AppRoles.User);
        var card = await TestCards.AddAsync(context, owner, 2000m, isDefault: true, last4: "3020");
        var eurCard = await TestCards.AddAsync(context, owner, 500m, currencyCode: CurrencyCodes.EUR, last4: "4378");
        var blockedCard = await TestCards.AddAsync(context, owner, 500m, statusCode: CardStatusCodes.Blocked, last4: "4181");
        var bamId = await context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync();
        context.ChangeTracker.Clear();
        return new Fixture(context, owner, other, card, eurCard, blockedCard, bamId);
    }

    [Fact]
    public async Task Create_TrimsName_AndStartsEmpty()
    {
        var f = await FixtureAsync();

        var goal = await f.Service.CreateAsync(new()
            { Name = "  Auto  ", TargetAmount = 8000m, CurrencyId = f.BamId, Deadline = Today.AddDays(30) });

        Assert.Equal(("Auto", 0m, 8000m, 0, 30, CurrencyCodes.BAM), (goal.Name, goal.CurrentAmount, goal.RemainingAmount,
            goal.Percent, goal.DaysLeft, goal.CurrencyCode));
        Assert.Null(goal.AchievedAt);
        var audit = await f.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal((AuditActions.SavingsGoalCreated, goal.Id, f.Owner.Id), (audit.Action, audit.EntityId, audit.ActorUserId));
    }

    [Fact]
    public async Task Create_RejectsPastDeadline_BlankName_AndUnknownCurrency()
    {
        var f = await FixtureAsync();

        var past = await Assert.ThrowsAsync<ValidationException>(() => f.Service.CreateAsync(new()
            { Name = "Auto", TargetAmount = 100m, CurrencyId = f.BamId, Deadline = Today.AddDays(-1) }));
        var blank = await Assert.ThrowsAsync<ValidationException>(() => f.Service.CreateAsync(new()
            { Name = "   ", TargetAmount = 100m, CurrencyId = f.BamId }));
        var currency = await Assert.ThrowsAsync<ValidationException>(() => f.Service.CreateAsync(new()
            { Name = "Auto", TargetAmount = 100m, CurrencyId = 999 }));

        Assert.Equal(SavingsGoalService.DeadlineInPast, past.Errors["deadline"].Single());
        Assert.Equal(SavingsGoalService.NameRequired, blank.Errors["name"].Single());
        Assert.Equal(SavingsGoalService.CurrencyMissing, currency.Errors["currencyId"].Single());
    }

    [Fact]
    public async Task Deposit_MovesMoney_RecordsMovementAndAudit()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();

        var goal = await f.Service.DepositAsync(id, f.Move(250m));

        Assert.Equal((250m, 750m, 25), (goal.CurrentAmount, goal.RemainingAmount, goal.Percent));
        Assert.Equal(1750m, await f.CardBalanceAsync(f.Card));
        var movement = await f.Context.SavingsMovements.AsNoTracking().SingleAsync();
        Assert.Equal((SavingsMovementType.Deposit, 250m, f.Card.Id), (movement.Type, movement.Amount, movement.CardId));
        var auditLog = await f.Context.AuditLogs.AsNoTracking().SingleAsync(a => a.Action == AuditActions.SavingsDeposit);
        Assert.Equal((id, f.Owner.Id), (auditLog.EntityId, auditLog.ActorUserId));
        // Admin čita opis na ekranu, pa u njemu stoji naziv cilja, a ne ID
        Assert.EndsWith($"cilj „{goal.Name}“.", auditLog.Description);
        Assert.Empty(f.Reached);
    }

    [Fact]
    public async Task Withdraw_MoreThanSaved_FailsWithoutChanges()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        await f.Service.DepositAsync(id, f.Move(100m));

        var exception = await Assert.ThrowsAsync<ValidationException>(() => f.Service.WithdrawAsync(id, f.Move(100.01m)));

        Assert.Equal(SavingsGoalService.MoreThanSaved("100,00 BAM"), exception.Errors["amount"].Single());
        Assert.Equal(1900m, await f.CardBalanceAsync(f.Card));
        Assert.Equal(100m, (await f.Service.GetMineByIdAsync(id)).CurrentAmount);
        Assert.Single(await f.Context.SavingsMovements.AsNoTracking().ToListAsync());
    }

    [Fact]
    public async Task Withdraw_ReturnsMoneyToCard()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        await f.Service.DepositAsync(id, f.Move(100m));

        var goal = await f.Service.WithdrawAsync(id, f.Move(40m));

        Assert.Equal(60m, goal.CurrentAmount);
        Assert.Equal(1940m, await f.CardBalanceAsync(f.Card));
        Assert.True(await f.Context.AuditLogs.AnyAsync(a => a.Action == AuditActions.SavingsWithdrawal));
    }

    [Fact]
    public async Task Move_RejectsInsufficientFunds_OtherCurrency_InactiveAndForeignCard()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync(target: 5000m);
        var foreign = await TestCards.AddAsync(f.Context, f.Other, 1000m, last4: "9999");

        var funds = await Assert.ThrowsAsync<ValidationException>(() => f.Service.DepositAsync(id, f.Move(2000.01m)));
        var currency = await Assert.ThrowsAsync<ValidationException>(() => f.Service.DepositAsync(id, f.Move(10m, f.EurCard)));
        var blocked = await Assert.ThrowsAsync<ValidationException>(() => f.Service.DepositAsync(id, f.Move(10m, f.BlockedCard)));
        var other = await Assert.ThrowsAsync<ValidationException>(() => f.Service.DepositAsync(id, f.Move(10m, foreign)));

        Assert.Equal(TransactionService.InsufficientFunds("3020"), funds.Errors["amount"].Single());
        Assert.Equal(TransactionService.CurrencyMismatch(CurrencyCodes.BAM), currency.Errors["cardId"].Single());
        Assert.Equal(TransactionService.CardNotActive("4181"), blocked.Errors["cardId"].Single());
        Assert.Equal(TransactionService.CardNotFound, other.Errors["cardId"].Single());
        Assert.Equal(2000m, await f.CardBalanceAsync(f.Card));
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-5)]
    [InlineData(0.001)]
    public async Task Move_InvalidAmount_IsRejected(decimal amount)
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();

        var exception = await Assert.ThrowsAsync<ValidationException>(() => f.Service.DepositAsync(id, f.Move(amount)));

        Assert.Equal(Money.InvalidAmount, exception.Errors["amount"].Single());
    }

    // Tačno dostizanje šalje jednu poruku. Sljedeća uplata, povlačenje ispod cilja i ponovno dostizanje ne šalju novu
    [Fact]
    public async Task ReachingTargetExactly_SendsOneMessage_OnlyTheFirstTime()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync(target: 500m);

        await f.Service.DepositAsync(id, f.Move(499.99m));
        var reached = await f.Service.DepositAsync(id, f.Move(0.01m));
        await f.Service.DepositAsync(id, f.Move(10m));
        await f.Service.WithdrawAsync(id, f.Move(100m));
        await f.Service.DepositAsync(id, f.Move(100m));

        Assert.NotNull(reached.AchievedAt);
        Assert.Equal((100, 0m), (reached.Percent, reached.RemainingAmount));
        var message = Assert.Single(f.Reached);
        Assert.Equal(id, message.SavingsGoalId);
        Assert.Equal(QueueNames.SavingsGoalReached, f.Publisher.Published.Single().Queue);
    }

    // Procenat se zaokružuje nadolje: 99,99 % nije 100 dok cilj nije dostignut, a preko cilja je najviše 100
    [Theory]
    [InlineData(999.99, 99)]
    [InlineData(0.01, 0)]
    [InlineData(333.33, 33)]
    [InlineData(1500, 100)]
    public void Percent_IsFlooredAndCapped(decimal saved, int percent)
    {
        var row = new SavingsGoalService.GoalRow(1, "Auto", 1000m, saved, 1, CurrencyCodes.BAM, null, null, DateTime.UtcNow);

        var response = SavingsGoalService.ToResponse(row, Today);

        Assert.Equal(percent, response.Percent);
        Assert.Equal(Math.Max(0, 1000m - saved), response.RemainingAmount);
        Assert.Null(response.DaysLeft);
    }

    [Fact]
    public void DaysLeft_IsNegative_WhenDeadlinePassed()
    {
        var row = new SavingsGoalService.GoalRow(1, "Auto", 1000m, 0m, 1, CurrencyCodes.BAM, Today.AddDays(-3), null,
            DateTime.UtcNow);

        Assert.Equal(-3, SavingsGoalService.ToResponse(row, Today).DaysLeft);
    }

    [Fact]
    public async Task Update_LoweringTargetBelowSaved_ReachesGoal()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync(target: 1000m);
        await f.Service.DepositAsync(id, f.Move(600m));

        var goal = await f.Service.UpdateAsync(id, new() { Name = "Manji auto", TargetAmount = 600m });

        Assert.Equal(("Manji auto", 100), (goal.Name, goal.Percent));
        Assert.NotNull(goal.AchievedAt);
        Assert.Single(f.Reached);
    }

    [Fact]
    public async Task Update_KeepsPassedDeadline_ButRejectsNewPastDeadline()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        var stored = await f.Context.SavingsGoals.SingleAsync(g => g.Id == id);
        stored.Deadline = Today.AddDays(-2);
        await f.Context.SaveChangesAsync();
        f.Context.ChangeTracker.Clear();

        var kept = await f.Service.UpdateAsync(id, new() { Name = "Auto", TargetAmount = 900m, Deadline = Today.AddDays(-2) });
        var exception = await Assert.ThrowsAsync<ValidationException>(() =>
            f.Service.UpdateAsync(id, new() { Name = "Auto", TargetAmount = 900m, Deadline = Today.AddDays(-1) }));

        Assert.Equal(900m, kept.TargetAmount);
        Assert.Equal(SavingsGoalService.DeadlineInPast, exception.Errors["deadline"].Single());
    }

    [Fact]
    public async Task Delete_WithMoney_IsRejected_AndEmptyGoalIsSoftDeleted()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        await f.Service.DepositAsync(id, f.Move(1240m));

        var exception = await Assert.ThrowsAsync<BusinessException>(() => f.Service.DeleteAsync(id));
        await f.Service.WithdrawAsync(id, f.Move(1240m));

        // API svaki zahtjev obrađuje u novom kontekstu, bez praćenih pokreta cilja
        f.Context.ChangeTracker.Clear();
        await f.Service.DeleteAsync(id);

        Assert.Equal("Prvo povucite 1.240,00 BAM s cilja.", exception.Message);
        await Assert.ThrowsAsync<NotFoundException>(() => f.Service.GetMineByIdAsync(id));
        Assert.True(await f.Context.SavingsGoals.IgnoreQueryFilters().AnyAsync(g => g.Id == id && g.IsDeleted));
    }

    [Fact]
    public async Task ForeignGoal_IsNotFound_ForEveryAction()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        f.CurrentUser.UserId = f.Other.Id;

        await Assert.ThrowsAsync<NotFoundException>(() => f.Service.GetMineByIdAsync(id));
        await Assert.ThrowsAsync<NotFoundException>(() => f.Service.UpdateAsync(id, new() { Name = "X", TargetAmount = 10m }));
        await Assert.ThrowsAsync<NotFoundException>(() => f.Service.DeleteAsync(id));
        await Assert.ThrowsAsync<NotFoundException>(() => f.Service.DepositAsync(id, f.Move(10m)));
        await Assert.ThrowsAsync<NotFoundException>(() => f.Service.GetMovementsAsync(id, new SavingsMovementSearchObject()));
        Assert.Equal(0, (await f.Service.GetMineAsync(new SavingsGoalSearchObject())).TotalCount);
    }

    [Fact]
    public async Task List_FiltersAchievedAndByName_NewestFirst()
    {
        var f = await FixtureAsync();
        var auto = await f.CreateAsync(target: 100m);
        var trip = (await f.Service.CreateAsync(new() { Name = "Ljetovanje", TargetAmount = 500m, CurrencyId = f.BamId })).Id;
        await f.Service.DepositAsync(auto, f.Move(100m));

        var achieved = await f.Service.GetMineAsync(new SavingsGoalSearchObject { Achieved = true });
        var active = await f.Service.GetMineAsync(new SavingsGoalSearchObject { Achieved = false });
        var byName = await f.Service.GetMineAsync(new SavingsGoalSearchObject { Fts = "Ljeto" });

        Assert.Equal([auto], achieved.Items.Select(g => g.Id));
        Assert.Equal([trip], active.Items.Select(g => g.Id));
        Assert.Equal([trip], byName.Items.Select(g => g.Id));
    }

    [Fact]
    public async Task Movements_AreNewestFirst_WithCardLast4()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        await f.Service.DepositAsync(id, f.Move(100m));
        await f.Service.WithdrawAsync(id, f.Move(30m));

        var movements = await f.Service.GetMovementsAsync(id, new SavingsMovementSearchObject());

        Assert.Equal([SavingsMovementType.Withdrawal, SavingsMovementType.Deposit], movements.Items.Select(m => m.Type));
        Assert.All(movements.Items, m => Assert.Equal("3020", m.CardLast4));
    }

    [Fact]
    public async Task Movements_FilterByTypeAndCard()
    {
        var f = await FixtureAsync();
        var id = await f.CreateAsync();
        await f.Service.DepositAsync(id, f.Move(100m));
        await f.Service.WithdrawAsync(id, f.Move(30m));

        var deposits = await f.Service.GetMovementsAsync(id,
            new SavingsMovementSearchObject { Type = SavingsMovementType.Deposit });
        var byCard = await f.Service.GetMovementsAsync(id, new SavingsMovementSearchObject { Fts = "3020" });
        var otherCard = await f.Service.GetMovementsAsync(id, new SavingsMovementSearchObject { Fts = "9999" });

        Assert.Equal(100m, Assert.Single(deposits.Items).Amount);
        Assert.Equal(1, deposits.TotalCount);
        Assert.Equal(2, byCard.TotalCount);
        Assert.Equal(0, otherCard.TotalCount);
    }
}
