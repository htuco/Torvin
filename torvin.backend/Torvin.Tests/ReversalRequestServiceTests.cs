using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Podnošenje, liste, otkazivanje i odbijanje zahtjeva za poništenje nad bazom u memoriji. Odobravanje je u
// ReversalApprovalTests, a istovremenost u ReversalRequestSqlServerTests
public class ReversalRequestServiceTests
{
    private const string Reason = "Greškom sam poslao pogrešnoj osobi.";

    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User sender, User receiver, User admin, Card senderCard,
        Card receiverCard)
    {
        public TorvinDbContext Context { get; } = context;
        public User Sender { get; } = sender;
        public User Receiver { get; } = receiver;
        public User Admin { get; } = admin;
        public Card SenderCard { get; } = senderCard;
        public Card ReceiverCard { get; } = receiverCard;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = sender.Id };
        public FakeMessagePublisher Publisher { get; } = new();

        public ReversalRequestService Service =>
            new(Context, CurrentUser, Publisher, new AuditService(Context, new HttpContextAccessor()),
                NullLogger<ReversalRequestService>.Instance);

        public void ActAs(User user) => CurrentUser.UserId = user.Id;

        public async Task<Transaction> TransactionAsync(string typeCode = TransactionTypeCodes.Transfer,
            string statusCode = TransactionStatusCodes.Completed, DateTime? createdAt = null)
        {
            var transaction = await TestTransactions.AddAsync(Context, SenderCard, ReceiverCard, 40m, typeCode, statusCode,
                createdAt);
            Context.ChangeTracker.Clear();
            return transaction;
        }

        public async Task<ReversalRequest> RequestAsync(Transaction transaction, ReversalRequestStatus status)
        {
            var request = new ReversalRequest
            {
                TransactionId = transaction.Id,
                RequestedByUserId = transaction.SenderUserId,
                Reason = Reason,
                Status = status,
            };
            Context.ReversalRequests.Add(request);
            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
            return request;
        }

        public Task<ReversalRequest> ReloadAsync(int id) =>
            Context.ReversalRequests.AsNoTracking().SingleAsync(r => r.Id == id);
    }

    private static async Task<Fixture> NewFixtureAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var sender = await TestUsers.AddAsync(context, "posiljalac", AppRoles.User);
        var receiver = await TestUsers.AddAsync(context, "primalac", AppRoles.User);
        var admin = await TestUsers.AddAsync(context, "admin", AppRoles.Admin);
        var senderCard = await TestCards.AddAsync(context, sender, 100m, isDefault: true, last4: "1111");
        var receiverCard = await TestCards.AddAsync(context, receiver, 100m, isDefault: true, last4: "2222");
        context.ChangeTracker.Clear();
        return new Fixture(context, sender, receiver, admin, senderCard, receiverCard);
    }

    private static ReversalRequestInsertRequest Ask(string? reason = Reason) => new() { Reason = reason };

    [Fact]
    public async Task Create_BySender_SavesPendingRequest_AndAudits()
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync();

        var response = await fixture.Service.CreateAsync(transaction.Id, Ask("  " + Reason + "  "));

        Assert.Equal(ReversalRequestStatus.Pending, response.Status);
        Assert.Equal(transaction.Id, response.TransactionId);
        Assert.Equal(transaction.ReferenceNumber, response.TransactionReferenceNumber);
        Assert.Equal(40m, response.Amount);
        Assert.Equal(CurrencyCodes.BAM, response.CurrencyCode);
        Assert.Equal(fixture.Sender.Id, response.RequestedByUserId);
        Assert.Equal(Reason, response.Reason);

        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal(AuditActions.ReversalRequested, audit.Action);
        Assert.Equal(nameof(ReversalRequest), audit.EntityType);
        Assert.Equal(response.Id, audit.EntityId);
        Assert.Equal(fixture.Sender.Id, audit.ActorUserId);
        Assert.Equal("""{"Status":"Pending"}""", audit.NewValues);
        Assert.Empty(fixture.Publisher.Published);
    }

    [Fact]
    public async Task Create_PaidMoneyRequest_IsAllowed()
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync(TransactionTypeCodes.MoneyRequest);

        var response = await fixture.Service.CreateAsync(transaction.Id, Ask());

        Assert.Equal(ReversalRequestStatus.Pending, response.Status);
    }

    [Fact]
    public async Task Create_ByReceiver_IsRejected_AndOthersTransaction_IsNotFound()
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync();

        fixture.ActAs(fixture.Receiver);
        var receiver = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.CreateAsync(transaction.Id, Ask()));
        fixture.ActAs(fixture.Admin);
        var stranger = await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.CreateAsync(transaction.Id, Ask()));

        Assert.Equal(ReversalRequestService.OnlySender, receiver.Message);
        Assert.Equal(TransactionService.NotFound, stranger.Message);
        Assert.False(await fixture.Context.ReversalRequests.AnyAsync());
    }

    [Theory]
    [InlineData(TransactionTypeCodes.OwnCardTransfer, TransactionStatusCodes.Completed)]
    [InlineData(TransactionTypeCodes.Correction, TransactionStatusCodes.Completed)]
    [InlineData(TransactionTypeCodes.TopUp, TransactionStatusCodes.Completed)]
    [InlineData(TransactionTypeCodes.StandingOrder, TransactionStatusCodes.Completed)]
    [InlineData(TransactionTypeCodes.Transfer, TransactionStatusCodes.Failed)]
    public async Task Create_ForNonReversibleTransaction_IsRejected(string typeCode, string statusCode)
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync(typeCode, statusCode);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.CreateAsync(transaction.Id, Ask()));

        Assert.Equal(ReversalRequestService.NotReversible, exception.Message);
    }

    [Fact]
    public async Task Create_AfterThirtyDays_IsRejected_ButJustBefore_IsAllowed()
    {
        var fixture = await NewFixtureAsync();
        var old = await fixture.TransactionAsync(createdAt: DateTime.UtcNow.AddDays(-31));
        var recent = await fixture.TransactionAsync(createdAt: DateTime.UtcNow.AddDays(-29));

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.CreateAsync(old.Id, Ask()));
        var response = await fixture.Service.CreateAsync(recent.Id, Ask());

        Assert.Equal(ReversalRequestService.TooOld, exception.Message);
        Assert.Equal(ReversalRequestStatus.Pending, response.Status);
    }

    [Theory]
    [InlineData(ReversalRequestStatus.Pending)]
    [InlineData(ReversalRequestStatus.Rejected)]
    [InlineData(ReversalRequestStatus.Approved)]
    public async Task Create_WhenRequestExists_IsRejected(ReversalRequestStatus existing)
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync(statusCode: existing == ReversalRequestStatus.Approved
            ? TransactionStatusCodes.Reversed
            : TransactionStatusCodes.Completed);
        await fixture.RequestAsync(transaction, existing);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.CreateAsync(transaction.Id, Ask()));

        Assert.Equal(ReversalRequestService.AlreadyRequested, exception.Message);
    }

    [Fact]
    public async Task Create_AfterCancelledRequest_IsAllowed()
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync();
        await fixture.RequestAsync(transaction, ReversalRequestStatus.Cancelled);

        var response = await fixture.Service.CreateAsync(transaction.Id, Ask());

        Assert.Equal(ReversalRequestStatus.Pending, response.Status);
        Assert.Equal(2, await fixture.Context.ReversalRequests.CountAsync(r => r.TransactionId == transaction.Id));
    }

    [Theory]
    [InlineData("          ")]
    [InlineData("  kratko  ")]
    [InlineData(null)]
    public async Task Create_WithoutRealReason_IsValidationError(string? reason)
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync();

        var exception = await Assert.ThrowsAsync<ValidationException>(() =>
            fixture.Service.CreateAsync(transaction.Id, Ask(reason)));

        Assert.Equal([ReversalRequestInsertRequest.ReasonLengthMessage], exception.Errors["reason"]);
    }

    [Fact]
    public async Task Create_ByBlockedUser_IsForbidden()
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync();
        var sender = await fixture.Context.Users.SingleAsync(u => u.Id == fixture.Sender.Id);
        sender.IsActive = false;
        await fixture.Context.SaveChangesAsync();
        fixture.Context.ChangeTracker.Clear();

        await Assert.ThrowsAsync<ForbiddenException>(() => fixture.Service.CreateAsync(transaction.Id, Ask()));
    }

    [Fact]
    public async Task GetMine_ReturnsOnlyMine_WithFilters()
    {
        var fixture = await NewFixtureAsync();
        var first = await fixture.TransactionAsync();
        var second = await fixture.TransactionAsync();
        var pending = await fixture.RequestAsync(first, ReversalRequestStatus.Pending);
        await fixture.RequestAsync(second, ReversalRequestStatus.Cancelled);

        // Primalac nema svojih zahtjeva, iako je učesnik obje transakcije
        fixture.ActAs(fixture.Receiver);
        Assert.Empty((await fixture.Service.GetMineAsync(new ReversalRequestSearchObject())).Items);

        fixture.ActAs(fixture.Sender);
        Assert.Equal(2, (await fixture.Service.GetMineAsync(new ReversalRequestSearchObject())).TotalCount);
        var byStatus = await fixture.Service.GetMineAsync(new ReversalRequestSearchObject { Status = ReversalRequestStatus.Pending });
        Assert.Equal(pending.Id, Assert.Single(byStatus.Items).Id);
        var byTransaction = await fixture.Service.GetMineAsync(new ReversalRequestSearchObject { TransactionId = second.Id });
        Assert.Equal(ReversalRequestStatus.Cancelled, Assert.Single(byTransaction.Items).Status);
        var byReference = await fixture.Service.GetMineAsync(new ReversalRequestSearchObject { Fts = first.ReferenceNumber });
        Assert.Equal(pending.Id, Assert.Single(byReference.Items).Id);
    }

    [Fact]
    public async Task GetMine_WithDateToBeforeDateFrom_IsValidationError()
    {
        var fixture = await NewFixtureAsync();
        var search = new ReversalRequestSearchObject
        {
            DateFrom = DateTimeOffset.UtcNow,
            DateTo = DateTimeOffset.UtcNow.AddDays(-1),
        };

        var exception = await Assert.ThrowsAsync<ValidationException>(() => fixture.Service.GetMineAsync(search));

        Assert.Equal([TransactionService.DateRangeInvalid], exception.Errors["dateTo"]);
    }

    [Fact]
    public async Task Cancel_Pending_BySender_MarksCancelled_AndAudits()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);

        var response = await fixture.Service.CancelAsync(request.Id);

        Assert.Equal(ReversalRequestStatus.Cancelled, response.Status);
        Assert.Null(response.DecidedAt);
        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal(AuditActions.ReversalCancelled, audit.Action);
        Assert.Equal("""{"Status":"Pending"}""", audit.OldValues);
        Assert.Equal("""{"Status":"Cancelled"}""", audit.NewValues);

        // Otkazivanje nema drugu stranu kojoj bi išla notifikacija
        Assert.Empty(fixture.Publisher.Published);
    }

    [Fact]
    public async Task Cancel_OthersRequest_IsNotFound_AndDecided_IsFinal()
    {
        var fixture = await NewFixtureAsync();
        var pending = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);
        var approved = await fixture.RequestAsync(
            await fixture.TransactionAsync(statusCode: TransactionStatusCodes.Reversed), ReversalRequestStatus.Approved);

        fixture.ActAs(fixture.Receiver);
        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.CancelAsync(pending.Id));
        fixture.ActAs(fixture.Sender);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.CancelAsync(approved.Id));

        Assert.Equal(ReversalRequestStateMachine.ApprovedIsFinal, exception.Message);
        Assert.Equal(ReversalRequestStatus.Pending, (await fixture.ReloadAsync(pending.Id)).Status);
    }

    [Fact]
    public async Task GetAll_FiltersByUserAndName_ForAdmin()
    {
        var fixture = await NewFixtureAsync();
        var mine = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);
        fixture.ActAs(fixture.Admin);

        var byUser = await fixture.Service.GetAllAsync(new AdminReversalRequestSearchObject { UserId = fixture.Sender.Id });
        var byOtherUser = await fixture.Service.GetAllAsync(new AdminReversalRequestSearchObject { UserId = fixture.Receiver.Id });
        var byName = await fixture.Service.GetAllAsync(new AdminReversalRequestSearchObject { Fts = "posiljalac" });

        Assert.Equal(mine.Id, Assert.Single(byUser.Items).Id);
        Assert.Empty(byOtherUser.Items);
        Assert.Equal(mine.Id, Assert.Single(byName.Items).Id);
    }

    [Fact]
    public async Task GetById_ReturnsRequestWithBothSidesOfTransaction()
    {
        var fixture = await NewFixtureAsync();
        var transaction = await fixture.TransactionAsync();
        var request = await fixture.RequestAsync(transaction, ReversalRequestStatus.Pending);
        fixture.ActAs(fixture.Admin);

        var detail = await fixture.Service.GetByIdAsync(request.Id);

        Assert.Equal(request.Id, detail.Request.Id);
        Assert.Equal(transaction.ReferenceNumber, detail.OriginalTransaction.ReferenceNumber);
        Assert.Equal(fixture.Sender.Id, detail.OriginalTransaction.SenderUserId);
        Assert.Equal("1111", detail.OriginalTransaction.SenderCardLast4);
        Assert.Equal(fixture.Receiver.Id, detail.OriginalTransaction.ReceiverUserId);
        Assert.Equal("2222", detail.OriginalTransaction.ReceiverCardLast4);
        Assert.Equal(TransactionTypeCodes.Transfer, detail.OriginalTransaction.TransactionTypeCode);
        Assert.Null(detail.CorrectiveTransactionReferenceNumber);
        Assert.Null(detail.DecidedByFirstName);
        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.GetByIdAsync(request.Id + 100));
    }

    [Fact]
    public async Task Reject_WithReason_SavesDecision_AndAudits()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);
        fixture.ActAs(fixture.Admin);

        var detail = await fixture.Service.RejectAsync(request.Id, new ReversalRejectRequest { Reason = "  Primalac je potvrdio uslugu.  " });

        Assert.Equal(ReversalRequestStatus.Rejected, detail.Request.Status);
        Assert.Equal("Primalac je potvrdio uslugu.", detail.Request.DecisionReason);
        Assert.NotNull(detail.Request.DecidedAt);
        Assert.Equal(fixture.Admin.LastName, detail.DecidedByLastName);
        Assert.Equal(TransactionStatusCodes.Completed, detail.OriginalTransaction.TransactionStatusCode);
        var audit = await fixture.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal(AuditActions.ReversalRejected, audit.Action);
        Assert.Equal(fixture.Admin.Id, audit.ActorUserId);
        Assert.Equal("""{"Status":"Rejected","DecisionReason":"Primalac je potvrdio uslugu."}""", audit.NewValues);

        Assert.Equal(2, fixture.Publisher.Published.Count);
        var (decisionQueue, decision) = fixture.Publisher.Published[0];
        Assert.Equal(QueueNames.ReversalDecided, decisionQueue);
        Assert.Equal(ReversalRequestStatus.Rejected, Assert.IsType<ReversalDecided>(decision).NewStatus);
        var (emailQueue, email) = fixture.Publisher.Published[1];
        Assert.Equal(QueueNames.Email, emailQueue);
        var mail = Assert.IsType<EmailRequested>(email);
        Assert.Equal("posiljalac@torvin.local", mail.To);
        Assert.Equal("Torvin: zahtjev za poništenje odbijen", mail.Subject);
        Assert.Contains("Obrazloženje: Primalac je potvrdio uslugu.", mail.Body);
    }

    // Odluka je snimljena prije objave, pa pad reda ne smije adminu javiti da odbijanje nije uspjelo
    [Fact]
    public async Task Reject_WhenQueueIsDown_IsStillSaved()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);
        fixture.ActAs(fixture.Admin);
        fixture.Publisher.OnPublish = _ => throw new InvalidOperationException("RabbitMQ nije dostupan");

        var detail = await fixture.Service.RejectAsync(request.Id, new ReversalRejectRequest { Reason = "Primalac je potvrdio uslugu." });

        Assert.Equal(ReversalRequestStatus.Rejected, detail.Request.Status);
        Assert.Equal(ReversalRequestStatus.Rejected, (await fixture.ReloadAsync(request.Id)).Status);
    }

    // Svaka objava ima svoj pokušaj: kad red odluka ne radi, mail podnosiocu ipak ide
    [Fact]
    public async Task Reject_WhenDecisionQueueFails_StillPublishesEmail()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);
        fixture.ActAs(fixture.Admin);
        fixture.Publisher.OnPublish = message => message is ReversalDecided
            ? throw new InvalidOperationException("Red odluka nije dostupan")
            : Task.CompletedTask;

        await fixture.Service.RejectAsync(request.Id, new ReversalRejectRequest { Reason = "Primalac je potvrdio uslugu." });

        var (queue, message) = Assert.Single(fixture.Publisher.Published);
        Assert.Equal(QueueNames.Email, queue);
        Assert.IsType<EmailRequested>(message);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("   ")]
    [InlineData(" ne ")]
    public async Task Reject_WithoutReason_IsValidationError_AndChangesNothing(string? reason)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(await fixture.TransactionAsync(), ReversalRequestStatus.Pending);
        fixture.ActAs(fixture.Admin);

        var exception = await Assert.ThrowsAsync<ValidationException>(() =>
            fixture.Service.RejectAsync(request.Id, new ReversalRejectRequest { Reason = reason }));

        Assert.Equal([ReversalRejectRequest.ReasonLengthMessage], exception.Errors["reason"]);
        Assert.Equal(ReversalRequestStatus.Pending, (await fixture.ReloadAsync(request.Id)).Status);
        Assert.False(await fixture.Context.AuditLogs.AnyAsync());
        Assert.Empty(fixture.Publisher.Published);
    }

    [Theory]
    [InlineData(ReversalRequestStatus.Rejected, ReversalRequestStateMachine.SameStatus)]
    [InlineData(ReversalRequestStatus.Approved, ReversalRequestStateMachine.ApprovedIsFinal)]
    [InlineData(ReversalRequestStatus.Cancelled, ReversalRequestStateMachine.CancelledIsFinal)]
    public async Task Reject_DecidedOrCancelled_IsRejected(ReversalRequestStatus status, string message)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(await fixture.TransactionAsync(), status);
        fixture.ActAs(fixture.Admin);

        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            fixture.Service.RejectAsync(request.Id, new ReversalRejectRequest { Reason = "Drugi razlog." }));

        Assert.Equal(message, exception.Message);
    }
}
