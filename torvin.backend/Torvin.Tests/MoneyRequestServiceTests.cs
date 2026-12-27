using System.Text.Json;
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
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Slanje zahtjeva, liste i prelazi bez novca nad bazom u memoriji. Plaćanje je u MoneyRequestPaymentTests, a
// istovremenost i unique indeks u MoneyRequestSqlServerTests
public class MoneyRequestServiceTests
{
    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User requester, User payer, User other)
    {
        public TorvinDbContext Context { get; } = context;
        public User Requester { get; } = requester;
        public User Payer { get; } = payer;
        public User Other { get; } = other;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = requester.Id };
        public FakeMessagePublisher Publisher { get; } = new();

        public MoneyRequestService Service =>
            new(Context, CurrentUser, Publisher, new AuditService(Context, new HttpContextAccessor()),
                NullLogger<MoneyRequestService>.Instance);

        public void ActAs(User user) => CurrentUser.UserId = user.Id;

        public Task<int> BamIdAsync() =>
            Context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync();

        public MoneyRequestInsertRequest Ask(User payer, decimal amount, int currencyId, string? note = null) => new()
        {
            PayerUserId = payer.Id,
            Amount = amount,
            CurrencyId = currencyId,
            Note = note,
        };

        // Zahtjev upisan direktno u bazu, u traženom statusu
        public async Task<MoneyRequest> AddAsync(User requester, User payer, MoneyRequestStatus status,
            decimal amount = 20m, DateTime? createdAt = null, string? note = null)
        {
            var request = new MoneyRequest
            {
                RequesterUserId = requester.Id,
                PayerUserId = payer.Id,
                Amount = amount,
                CurrencyId = await BamIdAsync(),
                Status = status,
                Note = note,

                // Interceptor postavlja CreatedAt samo kad nije zadan, a poslije ga ne mijenja
                CreatedAt = createdAt ?? default,
            };
            Context.MoneyRequests.Add(request);
            await Context.SaveChangesAsync();

            Context.ChangeTracker.Clear();
            return request;
        }

        public Task<MoneyRequest> ReloadAsync(MoneyRequest request) =>
            Context.MoneyRequests.AsNoTracking().SingleAsync(r => r.Id == request.Id);
    }

    private static async Task<Fixture> NewFixtureAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var requester = await TestUsers.AddAsync(context, "podnosilac", AppRoles.User);
        var payer = await TestUsers.AddAsync(context, "platilac", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "treci", AppRoles.User);
        await TestCards.AddAsync(context, requester, 0m, isDefault: true, last4: "1111");
        await TestCards.AddAsync(context, payer, 100m, isDefault: true, last4: "2222");
        await TestCards.AddAsync(context, other, 100m, isDefault: true, last4: "3333");
        return new Fixture(context, requester, payer, other);
    }

    private static async Task FieldErrorAsync(Func<Task> action, string field, string message)
    {
        var exception = await Assert.ThrowsAsync<ValidationException>(action);
        Assert.Equal([message], exception.Errors[field]);
    }

    // ---------- Slanje

    [Fact]
    public async Task Create_SavesPendingRequest_FromRequesterView()
    {
        var fixture = await NewFixtureAsync();

        var response = await fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 45.5m, await fixture.BamIdAsync(), "  Večera  "));

        Assert.Equal(TransactionDirection.Sent, response.Direction);
        Assert.Equal(fixture.Payer.Id, response.CounterpartyUserId);
        Assert.Equal(fixture.Payer.LastName, response.CounterpartyLastName);
        Assert.Equal(45.5m, response.Amount);
        Assert.Equal(CurrencyCodes.BAM, response.CurrencyCode);
        Assert.Equal("Večera", response.Note);
        Assert.Equal(MoneyRequestStatus.Pending, response.Status);
        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal((AuditActions.MoneyRequestCreated, response.Id, fixture.Requester.Id), (audit.Action, audit.EntityId, audit.ActorUserId));
        Assert.Null(response.RespondedAt);
        Assert.Null(response.TransactionId);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-5)]
    [InlineData(10.123)]
    [InlineData(100_000.01)]
    public async Task Create_InvalidAmount_IsRejected(decimal amount)
    {
        var fixture = await NewFixtureAsync();

        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, amount, 1)),
            "amount", Money.InvalidAmount);
    }

    [Fact]
    public async Task Create_FromSelf_IsRejected()
    {
        var fixture = await NewFixtureAsync();

        await FieldErrorAsync(
            async () => await fixture.Service.CreateAsync(fixture.Ask(fixture.Requester, 10m, await fixture.BamIdAsync())),
            "payerUserId", MoneyRequestService.CannotRequestFromSelf);
    }

    // Nepostojeći, blokiran, nepotvrđen i admin račun daju istu poruku, da se ne otkrije stanje tuđeg računa
    [Theory]
    [InlineData("missing")]
    [InlineData("blocked")]
    [InlineData("unconfirmed")]
    [InlineData("admin")]
    public async Task Create_PayerThatCannotPay_GetsSameMessage(string kind)
    {
        var fixture = await NewFixtureAsync();
        var payerId = kind switch
        {
            "missing" => 9999,
            "blocked" => (await TestUsers.AddAsync(fixture.Context, "blokiran", AppRoles.User, isActive: false)).Id,
            "unconfirmed" => (await TestUsers.AddAsync(fixture.Context, "nepotvrdjen", AppRoles.User, emailConfirmed: false)).Id,
            _ => (await TestUsers.AddAsync(fixture.Context, "admin", AppRoles.Admin)).Id,
        };
        var request = new MoneyRequestInsertRequest { PayerUserId = payerId, Amount = 10m, CurrencyId = await fixture.BamIdAsync() };

        await FieldErrorAsync(() => fixture.Service.CreateAsync(request), "payerUserId", TransactionService.RecipientNotFound);
    }

    [Fact]
    public async Task Create_MissingCurrency_IsRejected()
    {
        var fixture = await NewFixtureAsync();

        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 10m, 9999)),
            "currencyId", CardService.CurrencyMissing);
    }

    // Novac stiže na karticu podnosioca u valuti zahtjeva, pa bez nje zahtjev ne bi mogao biti plaćen
    [Fact]
    public async Task Create_RequesterWithoutCardInCurrency_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var eurId = await fixture.Context.Currencies.Where(c => c.Code == CurrencyCodes.EUR).Select(c => c.Id).SingleAsync();

        await FieldErrorAsync(() => fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 10m, eurId)),
            "currencyId", MoneyRequestService.RequesterHasNoCard(CurrencyCodes.EUR));
    }

    [Fact]
    public async Task Create_BlockedRequester_IsForbidden()
    {
        var fixture = await NewFixtureAsync();
        var requester = await fixture.Context.Users.SingleAsync(u => u.Id == fixture.Requester.Id);
        requester.IsActive = false;
        await fixture.Context.SaveChangesAsync();

        await Assert.ThrowsAsync<ForbiddenException>(async () =>
            await fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 10m, await fixture.BamIdAsync())));
    }

    [Theory]
    [InlineData(MoneyRequestStatus.Pending)]
    [InlineData(MoneyRequestStatus.Accepted)]
    public async Task Create_SecondOpenRequestToSamePerson_IsRejected(MoneyRequestStatus open)
    {
        var fixture = await NewFixtureAsync();
        await fixture.AddAsync(fixture.Requester, fixture.Payer, open);

        var exception = await Assert.ThrowsAsync<BusinessException>(async () =>
            await fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 10m, await fixture.BamIdAsync())));
        Assert.Equal(MoneyRequestService.AlreadyOpen, exception.Message);
    }

    // Zatvoren zahtjev ne smeta novom, a zahtjev u suprotnom smjeru je drugi par
    [Theory]
    [InlineData(MoneyRequestStatus.Rejected)]
    [InlineData(MoneyRequestStatus.Cancelled)]
    [InlineData(MoneyRequestStatus.Paid)]
    public async Task Create_AfterClosedRequest_OrOppositeDirection_IsAllowed(MoneyRequestStatus closed)
    {
        var fixture = await NewFixtureAsync();
        await fixture.AddAsync(fixture.Requester, fixture.Payer, closed);
        await fixture.AddAsync(fixture.Payer, fixture.Requester, MoneyRequestStatus.Pending);

        var response = await fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 10m, await fixture.BamIdAsync()));

        Assert.Equal(MoneyRequestStatus.Pending, response.Status);
    }

    // ---------- Liste i detalji

    [Fact]
    public async Task PhotoKey_IsOfTheOtherPerson_ForBothSides()
    {
        var fixture = await NewFixtureAsync();
        (fixture.Requester.PhotoKey, fixture.Payer.PhotoKey) = ("podnosilac", "platilac");
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);

        var asRequester = await fixture.Service.GetMineByIdAsync(request.Id);
        fixture.ActAs(fixture.Payer);
        var asPayer = await fixture.Service.GetMineByIdAsync(request.Id);

        Assert.Equal("platilac", asRequester.CounterpartyPhotoKey);
        Assert.Equal("podnosilac", asPayer.CounterpartyPhotoKey);
    }

    [Fact]
    public async Task GetMine_FiltersByDirectionAndStatus_AndHidesOthers()
    {
        var fixture = await NewFixtureAsync();
        var sent = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        var received = await fixture.AddAsync(fixture.Payer, fixture.Requester, MoneyRequestStatus.Rejected);
        await fixture.AddAsync(fixture.Payer, fixture.Other, MoneyRequestStatus.Pending);

        var all = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject());
        var onlySent = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject { Direction = TransactionDirection.Sent });
        var onlyReceived = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject
        {
            Direction = TransactionDirection.Received,
        });
        var rejected = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject { Status = MoneyRequestStatus.Rejected });

        Assert.Equal(2, all.TotalCount);
        Assert.Equal(sent.Id, Assert.Single(onlySent.Items).Id);
        var receivedItem = Assert.Single(onlyReceived.Items);
        Assert.Equal(received.Id, receivedItem.Id);
        Assert.Equal(TransactionDirection.Received, receivedItem.Direction);
        Assert.Equal(fixture.Payer.Id, receivedItem.CounterpartyUserId);
        Assert.Equal(received.Id, Assert.Single(rejected.Items).Id);
    }

    [Fact]
    public async Task GetMine_FiltersByPeriodAndText_NewestFirst()
    {
        var fixture = await NewFixtureAsync();
        var old = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Paid,
            createdAt: new DateTime(2026, 11, 1, 10, 0, 0, DateTimeKind.Utc), note: "Kino");
        var recent = await fixture.AddAsync(fixture.Requester, fixture.Other, MoneyRequestStatus.Pending,
            createdAt: new DateTime(2026, 12, 1, 10, 0, 0, DateTimeKind.Utc), note: "Večera");

        var all = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject());
        var december = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject
        {
            DateFrom = new DateTimeOffset(2026, 12, 1, 0, 0, 0, TimeSpan.FromHours(1)),
            DateTo = new DateTimeOffset(2027, 1, 1, 0, 0, 0, TimeSpan.FromHours(1)),
        });
        var byNote = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject { Fts = "Kino" });
        var byName = await fixture.Service.GetMineAsync(new MoneyRequestSearchObject { Fts = fixture.Other.LastName });

        Assert.Equal([recent.Id, old.Id], all.Items.Select(r => r.Id));
        Assert.Equal(recent.Id, Assert.Single(december.Items).Id);
        Assert.Equal(old.Id, Assert.Single(byNote.Items).Id);
        Assert.Equal(recent.Id, Assert.Single(byName.Items).Id);
    }

    // Admin traži i podnosioca i platioca po punom imenu ("Ime Prezime")
    [Fact]
    public async Task GetAll_FindsBothSidesByFullName()
    {
        var fixture = await NewFixtureAsync();
        var sent = await fixture.AddAsync(fixture.Other, fixture.Payer, MoneyRequestStatus.Pending);
        var received = await fixture.AddAsync(fixture.Requester, fixture.Other, MoneyRequestStatus.Paid);
        await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);

        var found = await fixture.Service.GetAllAsync(new AdminMoneyRequestSearchObject
        {
            Fts = $"{fixture.Other.FirstName} {fixture.Other.LastName}",
        });

        Assert.Equal([sent.Id, received.Id], found.Items.Select(r => r.Id).Order());
    }

    [Fact]
    public async Task GetMine_DateToBeforeDateFrom_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var search = new MoneyRequestSearchObject
        {
            DateFrom = new DateTimeOffset(2026, 12, 2, 0, 0, 0, TimeSpan.Zero),
            DateTo = new DateTimeOffset(2026, 12, 1, 0, 0, 0, TimeSpan.Zero),
        };

        await FieldErrorAsync(() => fixture.Service.GetMineAsync(search), "dateTo", TransactionService.DateRangeInvalid);
    }

    [Fact]
    public async Task GetMineById_OfOthers_IsNotFound()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(fixture.Other);

        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.GetMineByIdAsync(request.Id));
    }

    // ---------- Prelazi

    [Fact]
    public async Task Accept_ByPayer_SetsRespondedAt_AndWritesAudit()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(fixture.Payer);

        var response = await fixture.Service.AcceptAsync(request.Id);

        Assert.Equal(MoneyRequestStatus.Accepted, response.Status);
        Assert.Equal(TransactionDirection.Received, response.Direction);
        Assert.NotNull(response.RespondedAt);
        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal(AuditActions.MoneyRequestStatusChanged, audit.Action);
        Assert.Equal(nameof(MoneyRequest), audit.EntityType);
        Assert.Equal(request.Id, audit.EntityId);
        Assert.Equal(fixture.Payer.Id, audit.ActorUserId);
        Assert.Equal("""{"Status":"Pending"}""", audit.OldValues);
        Assert.Equal("""{"Status":"Accepted"}""", audit.NewValues);
    }

    [Fact]
    public async Task Reject_ByPayer_SavesTrimmedReason_InRequestAndAudit()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(fixture.Payer);

        var response = await fixture.Service.RejectAsync(request.Id,
            new ReasonRequest { Reason = "  Nisam bio na večeri.  " });

        Assert.Equal(MoneyRequestStatus.Rejected, response.Status);
        Assert.Equal("Nisam bio na večeri.", response.RejectionReason);
        Assert.NotNull(response.RespondedAt);
        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        using var newValues = JsonDocument.Parse(audit.NewValues!);
        Assert.Equal("Rejected", newValues.RootElement.GetProperty("Status").GetString());
        Assert.Equal("Nisam bio na večeri.", newValues.RootElement.GetProperty("RejectionReason").GetString());
        Assert.Contains("Nisam bio na večeri.", audit.Description);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("    ")]
    [InlineData("  ne  ")]
    public async Task Reject_WithoutRealReason_IsRejected(string? reason)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(fixture.Payer);

        await FieldErrorAsync(() => fixture.Service.RejectAsync(request.Id, new ReasonRequest { Reason = reason }),
            "reason", ReasonRequest.ReasonLengthMessage);
        Assert.Equal(MoneyRequestStatus.Pending, (await fixture.ReloadAsync(request)).Status);
    }

    [Theory]
    [InlineData(MoneyRequestStatus.Pending)]
    [InlineData(MoneyRequestStatus.Accepted)]
    public async Task Cancel_ByRequester_ClosesOpenRequest_WithoutRespondedAt(MoneyRequestStatus open)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, open);

        var response = await fixture.Service.CancelAsync(request.Id);

        Assert.Equal(MoneyRequestStatus.Cancelled, response.Status);
        Assert.Null(response.RespondedAt);
    }

    // Pogrešna strana dobija poruku iz state machine, a zahtjev ostaje kakav je bio
    [Fact]
    public async Task WrongSide_GetsStateMachineMessage()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);

        var accept = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.AcceptAsync(request.Id));
        fixture.ActAs(fixture.Payer);
        var cancel = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.CancelAsync(request.Id));

        Assert.Equal(MoneyRequestStateMachine.OnlyPayerResponds, accept.Message);
        Assert.Equal(MoneyRequestStateMachine.OnlyRequesterCancels, cancel.Message);
        Assert.Equal(MoneyRequestStatus.Pending, (await fixture.ReloadAsync(request)).Status);
        Assert.False(await fixture.Context.AuditLogs.AnyAsync());
    }

    // Token blokiranog korisnika važi do isteka: ni platilac ni podnosilac tada ne mijenjaju zahtjev
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task BlockedUser_CannotChangeRequest(bool blockPayer)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        var blocked = blockPayer ? fixture.Payer : fixture.Requester;
        var user = await fixture.Context.Users.SingleAsync(u => u.Id == blocked.Id);
        user.IsActive = false;
        await fixture.Context.SaveChangesAsync();
        fixture.ActAs(blocked);

        await Assert.ThrowsAsync<ForbiddenException>(() => blockPayer
            ? fixture.Service.AcceptAsync(request.Id)
            : fixture.Service.CancelAsync(request.Id));
        Assert.Equal(MoneyRequestStatus.Pending, (await fixture.ReloadAsync(request)).Status);
    }

    [Fact]
    public async Task Reject_AcceptedRequest_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Accepted);
        fixture.ActAs(fixture.Payer);

        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            fixture.Service.RejectAsync(request.Id, new ReasonRequest { Reason = "Predomislio sam se." }));

        Assert.Equal(MoneyRequestStateMachine.AcceptedCannotBeRejected, exception.Message);
    }

    // ---------- Poruka za Worker

    [Fact]
    public async Task Create_PublishesNewRequest_AfterSaving()
    {
        var fixture = await NewFixtureAsync();
        var savedWhenPublished = false;
        fixture.Publisher.OnPublish = async _ => savedWhenPublished = await fixture.Context.MoneyRequests.AsNoTracking().AnyAsync();

        var response = await fixture.Service.CreateAsync(fixture.Ask(fixture.Payer, 10m, await fixture.BamIdAsync()));

        var (queue, message) = Assert.Single(fixture.Publisher.Published);
        Assert.Equal(QueueNames.MoneyRequestStatus, queue);
        var changed = Assert.IsType<MoneyRequestStatusChanged>(message);
        Assert.Equal(response.Id, changed.MoneyRequestId);
        Assert.Null(changed.OldStatus);
        Assert.Equal(MoneyRequestStatus.Pending, changed.NewStatus);
        Assert.True(savedWhenPublished);
    }

    [Theory]
    [InlineData(MoneyRequestStatus.Accepted)]
    [InlineData(MoneyRequestStatus.Rejected)]
    [InlineData(MoneyRequestStatus.Cancelled)]
    public async Task Transition_PublishesOldAndNewStatus(MoneyRequestStatus toStatus)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(toStatus == MoneyRequestStatus.Cancelled ? fixture.Requester : fixture.Payer);

        await (toStatus switch
        {
            MoneyRequestStatus.Accepted => fixture.Service.AcceptAsync(request.Id),
            MoneyRequestStatus.Rejected => fixture.Service.RejectAsync(request.Id,
                new ReasonRequest { Reason = "Nisam bio na večeri." }),
            _ => fixture.Service.CancelAsync(request.Id),
        });

        var changed = Assert.IsType<MoneyRequestStatusChanged>(Assert.Single(fixture.Publisher.Published).Message);
        Assert.Equal(request.Id, changed.MoneyRequestId);
        Assert.Equal(MoneyRequestStatus.Pending, changed.OldStatus);
        Assert.Equal(toStatus, changed.NewStatus);
    }

    [Fact]
    public async Task ForbiddenTransition_PublishesNothing()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);

        await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.AcceptAsync(request.Id));

        Assert.Empty(fixture.Publisher.Published);
    }

    // Prelaz je snimljen i kad red ne radi: korisnik dobija odgovor, a greška ostaje u logu
    [Fact]
    public async Task UnavailableQueue_DoesNotFailTheTransition()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(fixture.Payer);
        fixture.Publisher.OnPublish = _ => throw new InvalidOperationException("RabbitMQ nije dostupan");

        var response = await fixture.Service.AcceptAsync(request.Id);

        Assert.Equal(MoneyRequestStatus.Accepted, response.Status);
        Assert.Equal(MoneyRequestStatus.Accepted, (await fixture.ReloadAsync(request)).Status);
    }

    [Fact]
    public async Task Transition_OnOthersRequest_IsNotFound()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(fixture.Requester, fixture.Payer, MoneyRequestStatus.Pending);
        fixture.ActAs(fixture.Other);

        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.AcceptAsync(request.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.CancelAsync(request.Id));
    }
}
