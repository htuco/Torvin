using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Odobravanje zahtjeva za poništenje (TransactionService.ApproveReversalAsync) nad bazom u memoriji: korektivna
// transakcija, povrat balansa i prelaz. Dva istovremena odobravanja su u ReversalRequestSqlServerTests
public class ReversalApprovalTests
{
    private sealed class TestCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    // Pošiljalac (kartica 1111, 60 BAM poslije prenosa) poslao je primaocu (kartica 2222, 140 BAM) 40 BAM
    private sealed class Fixture(TorvinDbContext context, User admin, Card senderCard, Card receiverCard,
        Transaction original)
    {
        public TorvinDbContext Context { get; } = context;
        public User Admin { get; } = admin;
        public Card SenderCard { get; } = senderCard;
        public Card ReceiverCard { get; } = receiverCard;
        public Transaction Original { get; } = original;
        public FakeMessagePublisher Publisher { get; } = new();

        public TransactionService Service =>
            new(Context, new TestCurrentUser(Admin.Id), Publisher, new AuditService(Context, new HttpContextAccessor()),
                NullLogger<TransactionService>.Instance);

        public async Task<ReversalRequest> RequestAsync(ReversalRequestStatus status = ReversalRequestStatus.Pending)
        {
            var request = new ReversalRequest
            {
                TransactionId = Original.Id,
                RequestedByUserId = Original.SenderUserId,
                Reason = "Greškom sam poslao pogrešnoj osobi.",
                Status = status,
            };
            Context.ReversalRequests.Add(request);
            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
            return request;
        }

        public async Task SetCardAsync(Card card, decimal? balance = null, string? statusCode = null)
        {
            var tracked = await Context.Cards.SingleAsync(c => c.Id == card.Id);
            tracked.Balance = balance ?? tracked.Balance;
            if (statusCode is not null)
            {
                tracked.CardStatusId = await Context.CardStatuses.Where(s => s.Code == statusCode).Select(s => s.Id).SingleAsync();
            }

            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
        }

        public Task<decimal> BalanceAsync(Card card) =>
            Context.Cards.AsNoTracking().Where(c => c.Id == card.Id).Select(c => c.Balance).SingleAsync();

        public Task<string> OriginalStatusAsync() =>
            Context.Transactions.AsNoTracking().Where(t => t.Id == Original.Id).Select(t => t.TransactionStatus.Code)
                .SingleAsync();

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
        var senderCard = await TestCards.AddAsync(context, sender, 60m, isDefault: true, last4: "1111");
        var receiverCard = await TestCards.AddAsync(context, receiver, 140m, isDefault: true, last4: "2222");
        var original = await TestTransactions.AddAsync(context, senderCard, receiverCard, 40m);
        context.ChangeTracker.Clear();
        return new Fixture(context, admin, senderCard, receiverCard, original);
    }

    // Ništa se ne mijenja: zahtjev u svom statusu, balansi, original i broj transakcija kakvi su bili, bez audita
    private static async Task AssertNothingChangedAsync(Fixture fixture, ReversalRequest request,
        ReversalRequestStatus status, decimal receiverBalance = 140m)
    {
        var reloaded = await fixture.ReloadAsync(request.Id);
        Assert.Equal(status, reloaded.Status);
        Assert.Null(reloaded.CorrectiveTransactionId);
        Assert.Equal(60m, await fixture.BalanceAsync(fixture.SenderCard));
        Assert.Equal(receiverBalance, await fixture.BalanceAsync(fixture.ReceiverCard));
        Assert.Equal(1, await fixture.Context.Transactions.CountAsync());
        Assert.False(await fixture.Context.AuditLogs.AnyAsync());
        Assert.Empty(fixture.Publisher.Published);
    }

    [Fact]
    public async Task Approve_ReturnsMoney_CreatesCorrection_AndMarksBothReversed()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();

        var detail = await fixture.Service.ApproveReversalAsync(request.Id);

        Assert.Equal(100m, await fixture.BalanceAsync(fixture.SenderCard));
        Assert.Equal(100m, await fixture.BalanceAsync(fixture.ReceiverCard));
        Assert.Equal(TransactionStatusCodes.Reversed, await fixture.OriginalStatusAsync());

        var correction = await fixture.Context.Transactions.AsNoTracking().Include(t => t.TransactionType)
            .SingleAsync(t => t.Id != fixture.Original.Id);
        Assert.Equal(TransactionTypeCodes.Correction, correction.TransactionType.Code);
        Assert.Equal(fixture.Original.Id, correction.OriginalTransactionId);
        Assert.Equal(fixture.ReceiverCard.Id, correction.SenderCardId);
        Assert.Equal(fixture.SenderCard.Id, correction.ReceiverCardId);
        Assert.Equal(40m, correction.Amount);
        Assert.Equal($"Povrat za {fixture.Original.ReferenceNumber}", correction.Note);

        var reloaded = await fixture.ReloadAsync(request.Id);
        Assert.Equal(ReversalRequestStatus.Approved, reloaded.Status);
        Assert.Equal(fixture.Admin.Id, reloaded.DecidedByUserId);
        Assert.NotNull(reloaded.DecidedAt);
        Assert.Equal(correction.Id, reloaded.CorrectiveTransactionId);

        Assert.Equal(ReversalRequestStatus.Approved, detail.Request.Status);
        Assert.Equal(correction.Id, detail.Request.CorrectiveTransactionId);
        Assert.Equal(correction.ReferenceNumber, detail.CorrectiveTransactionReferenceNumber);
        Assert.Equal(TransactionStatusCodes.Reversed, detail.OriginalTransaction.TransactionStatusCode);
        Assert.Equal(fixture.Admin.LastName, detail.DecidedByLastName);
    }

    [Fact]
    public async Task Approve_AuditsDecisionAndBooking_ByAdmin_WithoutTransactionCompletedEvent()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();

        await fixture.Service.ApproveReversalAsync(request.Id);

        var audits = await fixture.Context.AuditLogs.AsNoTracking().ToListAsync();
        Assert.Equal([AuditActions.ReversalApproved, AuditActions.TransactionCompleted], audits.Select(a => a.Action).Order());
        Assert.All(audits, a => Assert.Equal(fixture.Admin.Id, a.ActorUserId));
        var decision = audits.Single(a => a.Action == AuditActions.ReversalApproved);
        Assert.Equal(request.Id, decision.EntityId);
        Assert.Equal("""{"Status":"Pending"}""", decision.OldValues);
        Assert.Equal("""{"Status":"Approved"}""", decision.NewValues);
        var booking = audits.Single(a => a.Action == AuditActions.TransactionCompleted);
        Assert.Equal("""{"FromCardBalance":"140.00","ToCardBalance":"60.00"}""", booking.OldValues);
        Assert.Equal("""{"FromCardBalance":"100.00","ToCardBalance":"100.00"}""", booking.NewValues);

        // Korekcija nije nova uplata: budžet, anomalije i obavijest o prenosu je ne vide
        Assert.DoesNotContain(fixture.Publisher.Published, p => p.Message is TransactionCompleted);
    }

    [Fact]
    public async Task Approve_PublishesDecision_AndEmailToRequester()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();

        // Poruke idu tek kad je odluka snimljena
        fixture.Publisher.OnPublish = async _ =>
            Assert.Equal(ReversalRequestStatus.Approved, (await fixture.ReloadAsync(request.Id)).Status);
        await fixture.Service.ApproveReversalAsync(request.Id);

        Assert.Equal(2, fixture.Publisher.Published.Count);
        var (decisionQueue, decision) = fixture.Publisher.Published[0];
        Assert.Equal(QueueNames.ReversalDecided, decisionQueue);
        var decided = Assert.IsType<ReversalDecided>(decision);
        Assert.Equal(request.Id, decided.ReversalRequestId);
        Assert.Equal(ReversalRequestStatus.Approved, decided.NewStatus);

        var (emailQueue, email) = fixture.Publisher.Published[1];
        Assert.Equal(QueueNames.Email, emailQueue);
        var mail = Assert.IsType<EmailRequested>(email);
        Assert.Equal("posiljalac@torvin.local", mail.To);
        Assert.Equal("Torvin: zahtjev za poništenje odobren", mail.Subject);
        Assert.Contains($"Vaš zahtjev za poništenje transakcije {fixture.Original.ReferenceNumber} je odobren. Iznos 40,00 BAM je vraćen na vašu karticu.",
            mail.Body);
    }

    [Fact]
    public async Task ApproveTwice_SecondIsRejected_AndMoneyMovesOnce()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();
        await fixture.Service.ApproveReversalAsync(request.Id);
        fixture.Context.ChangeTracker.Clear();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.ApproveReversalAsync(request.Id));

        Assert.Equal(ReversalRequestStateMachine.SameStatus, exception.Message);
        Assert.Equal(100m, await fixture.BalanceAsync(fixture.SenderCard));
        Assert.Equal(100m, await fixture.BalanceAsync(fixture.ReceiverCard));
        Assert.Equal(2, await fixture.Context.Transactions.CountAsync());
    }

    [Theory]
    [InlineData(ReversalRequestStatus.Rejected, ReversalRequestStateMachine.RejectedIsFinal)]
    [InlineData(ReversalRequestStatus.Cancelled, ReversalRequestStateMachine.CancelledIsFinal)]
    public async Task Approve_RejectedOrCancelled_IsRejected(ReversalRequestStatus status, string message)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync(status);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.ApproveReversalAsync(request.Id));

        Assert.Equal(message, exception.Message);
        await AssertNothingChangedAsync(fixture, request, status);
    }

    [Fact]
    public async Task Approve_WhenReceiverLacksFunds_IsBlocked_AndRequestStaysPending()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();
        await fixture.SetCardAsync(fixture.ReceiverCard, balance: 39.99m);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.ApproveReversalAsync(request.Id));

        Assert.Equal(TransactionService.ReceiverInsufficientFunds("2222"), exception.Message);
        await AssertNothingChangedAsync(fixture, request, ReversalRequestStatus.Pending, receiverBalance: 39.99m);
        Assert.Equal(TransactionStatusCodes.Completed, await fixture.OriginalStatusAsync());
    }

    // Pri podnošenju je original bio uspješan, ali se odobravanje ne oslanja na to: poništen original se ne vraća dvaput
    [Fact]
    public async Task Approve_WhenOriginalIsNoLongerCompleted_IsBlocked()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();
        var original = await fixture.Context.Transactions.SingleAsync(t => t.Id == fixture.Original.Id);
        original.TransactionStatusId = await fixture.Context.TransactionStatuses
            .Where(s => s.Code == TransactionStatusCodes.Reversed).Select(s => s.Id).SingleAsync();
        await fixture.Context.SaveChangesAsync();
        fixture.Context.ChangeTracker.Clear();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.ApproveReversalAsync(request.Id));

        Assert.Equal(ReversalRequestService.NotReversible, exception.Message);
        await AssertNothingChangedAsync(fixture, request, ReversalRequestStatus.Pending);
    }

    [Fact]
    public async Task Approve_WithClosedCard_IsBlocked()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();
        await fixture.SetCardAsync(fixture.SenderCard, statusCode: CardStatusCodes.Closed);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => fixture.Service.ApproveReversalAsync(request.Id));

        Assert.Equal(TransactionService.ReversalCardClosed("1111"), exception.Message);
        await AssertNothingChangedAsync(fixture, request, ReversalRequestStatus.Pending);
    }

    // Izgubljena kartica ne prima uplate, ali prima povrat: vlasnik ga prebaci na drugu karticu (16b)
    [Fact]
    public async Task Approve_ToLostSenderCard_ReturnsMoney()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.RequestAsync();
        await fixture.SetCardAsync(fixture.SenderCard, statusCode: CardStatusCodes.Lost);

        await fixture.Service.ApproveReversalAsync(request.Id);

        Assert.Equal(100m, await fixture.BalanceAsync(fixture.SenderCard));
        Assert.Equal(ReversalRequestStatus.Approved, (await fixture.ReloadAsync(request.Id)).Status);
    }

    [Fact]
    public async Task Approve_Missing_IsNotFound()
    {
        var fixture = await NewFixtureAsync();

        var exception = await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.ApproveReversalAsync(999));

        Assert.Equal(ReversalRequestService.NotFound, exception.Message);
    }
}
