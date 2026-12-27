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
using Torvin.Services.StandingOrders;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Zakazivanje, izmjena, prelazi i liste trajnih naloga nad bazom u memoriji. Pauza uz karticu je u CardServiceTests
public class StandingOrderServiceTests
{
    private static DateOnly Today => NextRunCalculator.LocalDate(DateTime.UtcNow);

    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User owner, User recipient, User other, Card card,
        Card blockedCard, Card otherCard)
    {
        public TorvinDbContext Context { get; } = context;
        public User Owner { get; } = owner;
        public User Recipient { get; } = recipient;
        public User Other { get; } = other;
        public Card Card { get; } = card;
        public Card BlockedCard { get; } = blockedCard;
        public Card OtherCard { get; } = otherCard;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = owner.Id };
        public FakeMessagePublisher Publisher { get; } = new();

        public StandingOrderService Service =>
            new(Context, CurrentUser, Publisher, new AuditService(Context, new HttpContextAccessor()),
                NullLogger<StandingOrderService>.Instance);

        public void ActAs(User user) => CurrentUser.UserId = user.Id;

        public StandingOrderInsertRequest Insert(StandingOrderFrequency frequency = StandingOrderFrequency.Monthly,
            DateOnly? startDate = null, DateOnly? endDate = null, decimal amount = 50m) => new()
        {
            SourceCardId = Card.Id,
            RecipientUserId = Recipient.Id,
            Amount = amount,
            Frequency = frequency,
            StartDate = startDate ?? Today.AddDays(3),
            EndDate = endDate,
            Note = "  Kirija  ",
        };

        public static StandingOrderUpdateRequest UpdateOf(StandingOrder order, decimal amount = 75m) => new()
        {
            SourceCardId = order.SourceCardId,
            Amount = amount,
            Frequency = order.Frequency,
            StartDate = order.StartDate,
            EndDate = order.EndDate,
            Note = order.Note,
        };

        // Nalog upisan direktno u bazu, u traženom statusu
        public async Task<StandingOrder> AddAsync(StandingOrderStatus status, DateOnly? startDate = null,
            DateOnly? endDate = null, StandingOrderFrequency frequency = StandingOrderFrequency.Monthly, Card? card = null,
            User? owner = null)
        {
            var start = startDate ?? Today.AddDays(-40);
            var order = new StandingOrder
            {
                UserId = (owner ?? Owner).Id,
                SourceCardId = (card ?? Card).Id,
                RecipientUserId = Recipient.Id,
                Amount = 20m,
                Frequency = frequency,
                StartDate = start,
                EndDate = endDate,
                Status = status,
                NextExecutionAt = status == StandingOrderStatus.Active ? DateTime.UtcNow.AddDays(1) : null,
            };
            Context.StandingOrders.Add(order);
            await Context.SaveChangesAsync();

            Context.ChangeTracker.Clear();
            return order;
        }

        public async Task AddExecutionAsync(StandingOrder order, DateOnly date, bool succeeded)
        {
            Context.StandingOrderExecutions.Add(new StandingOrderExecution
            {
                StandingOrderId = order.Id,
                ScheduledFor = NextRunCalculator.ToRunUtc(date),
                AttemptNumber = 1,
                Status = succeeded ? StandingOrderExecutionStatus.Succeeded : StandingOrderExecutionStatus.Failed,
                FailureReason = succeeded ? null : "Nedovoljno sredstava na kartici.",
            });
            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
        }

        public Task<StandingOrder> ReloadAsync(StandingOrder order) =>
            Context.StandingOrders.AsNoTracking().SingleAsync(o => o.Id == order.Id);
    }

    private static async Task<Fixture> NewFixtureAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var recipient = await TestUsers.AddAsync(context, "primalac", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "treci", AppRoles.User);
        var card = await TestCards.AddAsync(context, owner, 500m, isDefault: true, last4: "1111");
        var blockedCard = await TestCards.AddAsync(context, owner, 0m, CardStatusCodes.Blocked, last4: "1112");
        await TestCards.AddAsync(context, recipient, 0m, isDefault: true, last4: "2222");
        var otherCard = await TestCards.AddAsync(context, other, 100m, isDefault: true, last4: "3333");
        context.ChangeTracker.Clear();
        return new Fixture(context, owner, recipient, other, card, blockedCard, otherCard);
    }

    private static async Task FieldErrorAsync(Func<Task> action, string field, string message)
    {
        var exception = await Assert.ThrowsAsync<ValidationException>(action);
        Assert.Equal([message], exception.Errors[field]);
    }

    private static async Task BusinessErrorAsync(Func<Task> action, string message)
    {
        var exception = await Assert.ThrowsAsync<BusinessException>(action);
        Assert.Equal(message, exception.Message);
    }

    // ---------- Kreiranje

    [Fact]
    public async Task Create_SavesActiveOrder_WithFirstRunAtStart()
    {
        var fixture = await NewFixtureAsync();
        var request = fixture.Insert();

        var response = await fixture.Service.CreateAsync(request);

        Assert.Equal(StandingOrderStatus.Active, response.Status);
        Assert.Equal(NextRunCalculator.ToRunUtc(request.StartDate), response.NextExecutionAt);
        Assert.Equal(fixture.Owner.Id, response.UserId);
        Assert.Equal(fixture.Recipient.Id, response.RecipientUserId);
        Assert.Equal("1111", response.SourceCardLast4);
        Assert.Equal(CurrencyCodes.BAM, response.CurrencyCode);
        Assert.Equal("Kirija", response.Note);
        Assert.Null(response.EndDate);
        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal((AuditActions.StandingOrderCreated, response.Id, fixture.Owner.Id), (audit.Action, audit.EntityId, audit.ActorUserId));
    }

    [Fact]
    public async Task Create_Once_SetsEndDateToStart()
    {
        var fixture = await NewFixtureAsync();
        var start = Today.AddDays(5);

        var response = await fixture.Service.CreateAsync(
            fixture.Insert(StandingOrderFrequency.Once, start, endDate: start.AddMonths(2)));

        Assert.Equal(start, response.EndDate);
    }

    [Fact]
    public async Task Create_StartToday_IsAllowed()
    {
        var fixture = await NewFixtureAsync();

        var response = await fixture.Service.CreateAsync(fixture.Insert(startDate: Today));

        Assert.Equal(NextRunCalculator.ToRunUtc(Today), response.NextExecutionAt);
    }

    [Fact]
    public async Task Create_ForeignCard_IsRejectedLikeMissingCard()
    {
        var fixture = await NewFixtureAsync();
        var request = fixture.Insert();
        request.SourceCardId = fixture.OtherCard.Id;

        await FieldErrorAsync(() => fixture.Service.CreateAsync(request), "sourceCardId", CardService.NotFound);
    }

    [Fact]
    public async Task Create_BlockedCard_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var request = fixture.Insert();
        request.SourceCardId = fixture.BlockedCard.Id;

        await FieldErrorAsync(() => fixture.Service.CreateAsync(request), "sourceCardId", StandingOrderService.SourceCardNotActive);
    }

    [Fact]
    public async Task Create_ToSelf_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var request = fixture.Insert();
        request.RecipientUserId = fixture.Owner.Id;

        await FieldErrorAsync(() => fixture.Service.CreateAsync(request), "recipientUserId", StandingOrderService.CannotPaySelf);
    }

    [Fact]
    public async Task Create_BlockedRecipient_IsRejectedLikeMissing()
    {
        var fixture = await NewFixtureAsync();
        var blocked = await TestUsers.AddAsync(fixture.Context, "blokiran", AppRoles.User, isActive: false);
        await TestCards.AddAsync(fixture.Context, blocked, 0m, last4: "4444");
        var request = fixture.Insert();
        request.RecipientUserId = blocked.Id;

        await FieldErrorAsync(() => fixture.Service.CreateAsync(request), "recipientUserId", TransactionService.RecipientNotFound);
    }

    [Fact]
    public async Task Create_InvalidDates_AreRejected()
    {
        var fixture = await NewFixtureAsync();

        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Insert(startDate: Today.AddDays(-1))),
            "startDate", StandingOrderService.StartDateInPast);
        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Insert(startDate: Today.AddDays(366))),
            "startDate", StandingOrderService.StartDateTooFar);
        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Insert(startDate: Today.AddDays(5), endDate: Today.AddDays(4))),
            "endDate", StandingOrderService.EndBeforeStart);
    }

    [Fact]
    public async Task Create_InvalidAmountOrFrequency_IsRejected()
    {
        var fixture = await NewFixtureAsync();

        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Insert(amount: 0.001m)), "amount",
            Torvin.Model.Validation.Money.InvalidAmount);
        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Insert((StandingOrderFrequency)9)), "frequency",
            StandingOrderInsertRequest.FrequencyMessage);
    }

    [Fact]
    public async Task Create_BlockedOwner_IsForbidden()
    {
        var fixture = await NewFixtureAsync();
        var owner = await fixture.Context.Users.SingleAsync(u => u.Id == fixture.Owner.Id);
        owner.IsActive = false;
        await fixture.Context.SaveChangesAsync();

        await Assert.ThrowsAsync<ForbiddenException>(() => fixture.Service.CreateAsync(fixture.Insert()));
    }

    // ---------- Vlasništvo

    [Fact]
    public async Task ForeignOrder_IsNotFound_ForEveryAction()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active);
        fixture.ActAs(fixture.Other);
        var service = fixture.Service;

        await Assert.ThrowsAsync<NotFoundException>(() => service.GetMineByIdAsync(order.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => service.UpdateAsync(order.Id, Fixture.UpdateOf(order)));
        await Assert.ThrowsAsync<NotFoundException>(() => service.PauseAsync(order.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => service.ResumeAsync(order.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => service.CancelAsync(order.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => service.GetMyExecutionsAsync(order.Id, new StandingOrderExecutionSearchObject()));
        Assert.Equal(StandingOrderStatus.Active, (await fixture.ReloadAsync(order)).Status);
    }

    // ---------- Prelazi

    [Fact]
    public async Task Pause_ClearsNextRun_AndWritesAudit()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active);

        var response = await fixture.Service.PauseAsync(order.Id);

        Assert.Equal(StandingOrderStatus.Paused, response.Status);
        Assert.Null(response.NextExecutionAt);
        var log = await fixture.Context.AuditLogs.SingleAsync(a => a.Action == AuditActions.StandingOrderStatusChanged);
        Assert.Equal(order.Id, log.EntityId);
        Assert.Equal(fixture.Owner.Id, log.ActorUserId);
    }

    [Fact]
    public async Task Cancel_FromPaused_IsFinal()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused);

        var response = await fixture.Service.CancelAsync(order.Id);

        Assert.Equal(StandingOrderStatus.Cancelled, response.Status);
        await BusinessErrorAsync(() => fixture.Service.ResumeAsync(order.Id), StandingOrderStateMachine.CancelledIsFinal);
    }

    [Fact]
    public async Task Resume_ComputesNextRun_WithoutCatchingUpMissedTerms()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused, startDate: Today.AddDays(-30),
            frequency: StandingOrderFrequency.Weekly);

        var response = await fixture.Service.ResumeAsync(order.Id);

        var expected = NextRunCalculator.NextRunUtc(StandingOrderFrequency.Weekly, order.StartDate, null, Today);
        Assert.Equal(StandingOrderStatus.Active, response.Status);
        Assert.Equal(expected, response.NextExecutionAt);
    }

    // Termin izvršen danas se ne ponavlja kad se nalog istog dana pauzira i nastavi
    [Fact]
    public async Task Resume_SameDay_DoesNotRepeatTodaysExecutedTerm()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused, startDate: Today, frequency: StandingOrderFrequency.Daily);
        await fixture.AddExecutionAsync(order, Today, succeeded: true);

        var response = await fixture.Service.ResumeAsync(order.Id);

        Assert.Equal(NextRunCalculator.ToRunUtc(Today.AddDays(1)), response.NextExecutionAt);
    }

    [Fact]
    public async Task Resume_WithInactiveCard_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused, card: fixture.BlockedCard);

        await BusinessErrorAsync(() => fixture.Service.ResumeAsync(order.Id), StandingOrderService.SourceCardNotActive);
        Assert.Equal(StandingOrderStatus.Paused, (await fixture.ReloadAsync(order)).Status);
    }

    [Fact]
    public async Task Resume_AfterEndDate_IsRejected_AndStaysPaused()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused, startDate: Today.AddDays(-60),
            endDate: Today.AddDays(-1));

        await BusinessErrorAsync(() => fixture.Service.ResumeAsync(order.Id), StandingOrderService.NoRunsLeftOnResume);
        Assert.Equal(StandingOrderStatus.Paused, (await fixture.ReloadAsync(order)).Status);
    }

    [Fact]
    public async Task Pause_PausedOrder_SaysSameStatus()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused);

        await BusinessErrorAsync(() => fixture.Service.PauseAsync(order.Id), StandingOrderStateMachine.SameStatus);
    }

    // ---------- Izmjena

    [Fact]
    public async Task Update_ActiveOrder_ChangesFields_RecomputesNextRun_AndWritesAudit()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active, startDate: Today.AddDays(2));
        var request = Fixture.UpdateOf(order, amount: 99.5m);
        request.Frequency = StandingOrderFrequency.Weekly;
        request.StartDate = Today.AddDays(4);

        var response = await fixture.Service.UpdateAsync(order.Id, request);

        Assert.Equal(99.5m, response.Amount);
        Assert.Equal(StandingOrderFrequency.Weekly, response.Frequency);
        Assert.Equal(NextRunCalculator.ToRunUtc(Today.AddDays(4)), response.NextExecutionAt);
        Assert.True(await fixture.Context.AuditLogs.AnyAsync(a => a.Action == AuditActions.StandingOrderUpdated
            && a.EntityId == order.Id));
    }

    [Fact]
    public async Task Update_PausedOrder_KeepsNoNextRun_AndMayKeepBlockedCard()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Paused, card: fixture.BlockedCard);

        var response = await fixture.Service.UpdateAsync(order.Id, Fixture.UpdateOf(order));

        Assert.Equal(75m, response.Amount);
        Assert.Null(response.NextExecutionAt);
        Assert.Equal(StandingOrderStatus.Paused, response.Status);
    }

    [Fact]
    public async Task Update_ActiveOrder_ToBlockedCard_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active);
        var request = Fixture.UpdateOf(order);
        request.SourceCardId = fixture.BlockedCard.Id;

        await FieldErrorAsync(() => fixture.Service.UpdateAsync(order.Id, request), "sourceCardId",
            StandingOrderService.SourceCardNotActive);
    }

    [Theory]
    [InlineData(StandingOrderStatus.Cancelled)]
    [InlineData(StandingOrderStatus.Completed)]
    [InlineData(StandingOrderStatus.Failed)]
    public async Task Update_FinalOrder_IsRejected(StandingOrderStatus status)
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(status);

        await BusinessErrorAsync(() => fixture.Service.UpdateAsync(order.Id, Fixture.UpdateOf(order)),
            StandingOrderStateMachine.EditNotAllowed);
    }

    [Fact]
    public async Task Update_StartDate_AfterExecution_IsLocked()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active);
        await fixture.AddExecutionAsync(order, order.StartDate, succeeded: true);
        var request = Fixture.UpdateOf(order);
        request.StartDate = Today.AddDays(1);

        await FieldErrorAsync(() => fixture.Service.UpdateAsync(order.Id, request), "startDate",
            StandingOrderService.StartDateLocked);
    }

    // Izvršavan nalog zadržava početak u prošlosti, a nova granica kraja ga ne smije ostaviti bez termina
    [Fact]
    public async Task Update_ExecutedOrder_EndDateInPast_HasNoRunsLeft()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active, startDate: Today.AddDays(-40));
        await fixture.AddExecutionAsync(order, order.StartDate, succeeded: true);
        var request = Fixture.UpdateOf(order);
        request.EndDate = Today.AddDays(-1);

        await FieldErrorAsync(() => fixture.Service.UpdateAsync(order.Id, request), "endDate", StandingOrderService.NoRunsLeft);
    }

    // ---------- Liste

    [Fact]
    public async Task GetMine_ReturnsOnlyMine_FilteredAndPaged()
    {
        var fixture = await NewFixtureAsync();
        await fixture.AddAsync(StandingOrderStatus.Active);
        await fixture.AddAsync(StandingOrderStatus.Paused, frequency: StandingOrderFrequency.Weekly);
        await fixture.AddAsync(StandingOrderStatus.Active, frequency: StandingOrderFrequency.Weekly);
        await fixture.AddAsync(StandingOrderStatus.Active, owner: fixture.Other, card: fixture.OtherCard);

        var all = await fixture.Service.GetMineAsync(new StandingOrderSearchObject());
        var activeWeekly = await fixture.Service.GetMineAsync(new StandingOrderSearchObject
        {
            Status = StandingOrderStatus.Active,
            Frequency = StandingOrderFrequency.Weekly,
        });
        var page = await fixture.Service.GetMineAsync(new StandingOrderSearchObject { PageSize = 2 });

        Assert.Equal(3, all.TotalCount);
        Assert.All(all.Items, o => Assert.Equal(fixture.Owner.Id, o.UserId));
        Assert.Single(activeWeekly.Items);
        Assert.Equal(2, page.Items.Count);
        Assert.Equal(3, page.TotalCount);
    }

    [Fact]
    public async Task GetMine_Empty_ReturnsEmptyPage()
    {
        var fixture = await NewFixtureAsync();

        var page = await fixture.Service.GetMineAsync(new StandingOrderSearchObject());

        Assert.Empty(page.Items);
        Assert.Equal(0, page.TotalCount);
    }

    [Fact]
    public async Task Executions_AreNewestFirst()
    {
        var fixture = await NewFixtureAsync();
        var order = await fixture.AddAsync(StandingOrderStatus.Active);
        await fixture.AddExecutionAsync(order, order.StartDate, succeeded: true);
        await fixture.AddExecutionAsync(order, order.StartDate.AddMonths(1), succeeded: false);

        var page = await fixture.Service.GetMyExecutionsAsync(order.Id, new StandingOrderExecutionSearchObject());
        var succeeded = new StandingOrderExecutionSearchObject { Status = StandingOrderExecutionStatus.Succeeded };
        var mine = await fixture.Service.GetMyExecutionsAsync(order.Id, succeeded);
        var admin = await fixture.Service.GetExecutionsAsync(order.Id, succeeded);

        Assert.Equal(2, page.TotalCount);
        Assert.Equal(StandingOrderExecutionStatus.Failed, page.Items[0].Status);
        Assert.Equal("Nedovoljno sredstava na kartici.", page.Items[0].FailureReason);
        Assert.Equal(StandingOrderExecutionStatus.Succeeded, Assert.Single(mine.Items).Status);
        Assert.Equal(StandingOrderExecutionStatus.Succeeded, Assert.Single(admin.Items).Status);
    }

    [Fact]
    public async Task Admin_GetAll_FiltersByUserAndOwnerName()
    {
        var fixture = await NewFixtureAsync();
        await fixture.AddAsync(StandingOrderStatus.Active);
        var foreign = await fixture.AddAsync(StandingOrderStatus.Paused, owner: fixture.Other, card: fixture.OtherCard);

        var all = await fixture.Service.GetAllAsync(new AdminStandingOrderSearchObject());
        var byUser = await fixture.Service.GetAllAsync(new AdminStandingOrderSearchObject { UserId = fixture.Other.Id });
        var byName = await fixture.Service.GetAllAsync(new AdminStandingOrderSearchObject { Fts = "treci" });
        // Puno ime ("Ime Prezime"), kako ga admin upiše u pretragu
        var byFullName = await fixture.Service.GetAllAsync(new AdminStandingOrderSearchObject
        {
            Fts = $"{fixture.Other.FirstName} {fixture.Other.LastName}",
        });
        var executions = await fixture.Service.GetExecutionsAsync(foreign.Id, new StandingOrderExecutionSearchObject());

        Assert.Equal(2, all.TotalCount);
        Assert.Equal(foreign.Id, Assert.Single(byUser.Items).Id);
        Assert.Equal(foreign.Id, Assert.Single(byName.Items).Id);
        Assert.Equal(foreign.Id, Assert.Single(byFullName.Items).Id);
        Assert.Empty(executions.Items);
        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.GetByIdAsync(999));
    }
}
