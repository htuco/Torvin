using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Plaćanje prihvaćenog zahtjeva za novac (TransactionService.PayMoneyRequestAsync) nad bazom u memoriji. Dva
// istovremena plaćanja su u MoneyRequestSqlServerTests
public class MoneyRequestPaymentTests
{
    private sealed class TestCurrentUser : ICurrentUserService
    {
        public int UserId { get; set; }
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class Fixture(TorvinDbContext context, User requester, User payer, Card requesterCard, Card payerCard)
    {
        public TorvinDbContext Context { get; } = context;
        public User Requester { get; } = requester;
        public User Payer { get; } = payer;
        public Card RequesterCard { get; } = requesterCard;
        public Card PayerCard { get; } = payerCard;
        public TestCurrentUser CurrentUser { get; } = new() { UserId = payer.Id };
        public FakeMessagePublisher Publisher { get; } = new();

        public TransactionService Service =>
            new(Context, CurrentUser, Publisher, new AuditService(Context, new HttpContextAccessor()),
                NullLogger<TransactionService>.Instance);

        public void ActAs(User user) => CurrentUser.UserId = user.Id;

        public async Task<MoneyRequest> AddAsync(MoneyRequestStatus status, decimal amount = 40m)
        {
            var request = new MoneyRequest
            {
                RequesterUserId = Requester.Id,
                PayerUserId = Payer.Id,
                Amount = amount,
                CurrencyId = RequesterCard.CurrencyId,
                Note = "Pola računa",
                Status = status,
            };
            Context.MoneyRequests.Add(request);
            await Context.SaveChangesAsync();
            Context.ChangeTracker.Clear();
            return request;
        }

        public Task<MoneyRequest> ReloadAsync(MoneyRequest request) =>
            Context.MoneyRequests.AsNoTracking().SingleAsync(r => r.Id == request.Id);

        public Task<decimal> BalanceAsync(Card card) =>
            Context.Cards.AsNoTracking().Where(c => c.Id == card.Id).Select(c => c.Balance).SingleAsync();
    }

    private static async Task<Fixture> NewFixtureAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var requester = await TestUsers.AddAsync(context, "podnosilac", AppRoles.User);
        var payer = await TestUsers.AddAsync(context, "platilac", AppRoles.User);
        var requesterCard = await TestCards.AddAsync(context, requester, 10m, isDefault: true, last4: "1111");
        var payerCard = await TestCards.AddAsync(context, payer, 100m, isDefault: true, last4: "2222");
        context.ChangeTracker.Clear();
        return new Fixture(context, requester, payer, requesterCard, payerCard);
    }

    private static MoneyRequestPayRequest From(Card card) => new() { FromCardId = card.Id };

    // Ništa se ne mijenja: zahtjev ostaje u svom statusu, balansi i transakcije kakvi su bili
    private static async Task AssertNothingChangedAsync(Fixture fixture, MoneyRequest request, MoneyRequestStatus status)
    {
        var reloaded = await fixture.ReloadAsync(request);
        Assert.Equal(status, reloaded.Status);
        Assert.Null(reloaded.TransactionId);
        Assert.Equal(100m, await fixture.BalanceAsync(fixture.PayerCard));
        Assert.Equal(10m, await fixture.BalanceAsync(fixture.RequesterCard));
        Assert.False(await fixture.Context.Transactions.AnyAsync());
        Assert.False(await fixture.Context.AuditLogs.AnyAsync());
    }

    [Fact]
    public async Task Pay_MovesMoney_MarksPaid_LinksTransaction_AndAuditsBoth()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted);

        var response = await fixture.Service.PayMoneyRequestAsync(request.Id, From(fixture.PayerCard));

        Assert.Equal(60m, await fixture.BalanceAsync(fixture.PayerCard));
        Assert.Equal(50m, await fixture.BalanceAsync(fixture.RequesterCard));
        Assert.Equal(TransactionDirection.Sent, response.Direction);
        Assert.Equal(TransactionTypeCodes.MoneyRequest, response.TransactionTypeCode);
        Assert.Equal(fixture.Requester.Id, response.CounterpartyUserId);
        Assert.Equal("Pola računa", response.Note);

        var reloaded = await fixture.ReloadAsync(request);
        Assert.Equal(MoneyRequestStatus.Paid, reloaded.Status);
        Assert.Equal(response.Id, reloaded.TransactionId);

        var actions = await fixture.Context.AuditLogs.AsNoTracking().Select(a => a.Action).ToListAsync();
        Assert.Equal([AuditActions.MoneyRequestStatusChanged, AuditActions.TransactionCompleted], actions.Order());
        var requestAudit = await fixture.Context.AuditLogs.AsNoTracking()
            .SingleAsync(a => a.Action == AuditActions.MoneyRequestStatusChanged);
        Assert.Equal("""{"Status":"Accepted"}""", requestAudit.OldValues);
        Assert.Equal("""{"Status":"Paid"}""", requestAudit.NewValues);
        var paymentAudit = await fixture.Context.AuditLogs.AsNoTracking()
            .SingleAsync(a => a.Action == AuditActions.TransactionCompleted);
        Assert.StartsWith("Plaćanje zahtjeva za novac: 40.00", paymentAudit.Description);

        // Obje strane dobijaju obavijest iz TransactionCompleted, kao kod svakog prenosa
        var (queue, message) = Assert.Single(fixture.Publisher.Published);
        Assert.Equal(ExchangeNames.TransactionCompleted, queue);
        Assert.Equal(response.Id, Assert.IsType<TransactionCompleted>(message).TransactionId);
    }

    [Fact]
    public async Task Pay_WithInsufficientFunds_LeavesRequestAccepted()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted, amount: 150m);

        var exception = await Assert.ThrowsAsync<ValidationException>(() =>
            fixture.Service.PayMoneyRequestAsync(request.Id, From(fixture.PayerCard)));

        Assert.Equal([TransactionService.InsufficientFunds("2222")], exception.Errors["fromCardId"]);
        await AssertNothingChangedAsync(fixture, request, MoneyRequestStatus.Accepted);
    }

    [Theory]
    [InlineData(MoneyRequestStatus.Pending, MoneyRequestStateMachine.AcceptBeforePaying)]
    [InlineData(MoneyRequestStatus.Rejected, MoneyRequestStateMachine.RejectedIsFinal)]
    [InlineData(MoneyRequestStatus.Cancelled, MoneyRequestStateMachine.CancelledIsFinal)]
    [InlineData(MoneyRequestStatus.Paid, MoneyRequestStateMachine.SameStatus)]
    public async Task Pay_NotAcceptedRequest_IsRejected(MoneyRequestStatus status, string message)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(status);

        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            fixture.Service.PayMoneyRequestAsync(request.Id, From(fixture.PayerCard)));

        Assert.Equal(message, exception.Message);
        await AssertNothingChangedAsync(fixture, request, status);
    }

    [Fact]
    public async Task Pay_ByRequester_IsRejected()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted);
        fixture.ActAs(fixture.Requester);

        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            fixture.Service.PayMoneyRequestAsync(request.Id, From(fixture.RequesterCard)));

        Assert.Equal(MoneyRequestStateMachine.OnlyPayerResponds, exception.Message);
        await AssertNothingChangedAsync(fixture, request, MoneyRequestStatus.Accepted);
    }

    [Fact]
    public async Task Pay_OthersRequest_IsNotFound()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted);
        var other = await TestUsers.AddAsync(fixture.Context, "treci", AppRoles.User);
        var otherCard = await TestCards.AddAsync(fixture.Context, other, 100m, last4: "3333");
        fixture.ActAs(other);

        await Assert.ThrowsAsync<NotFoundException>(() => fixture.Service.PayMoneyRequestAsync(request.Id, From(otherCard)));
    }

    // Kartica mora biti moja, aktivna i u valuti zahtjeva
    [Theory]
    [InlineData("others")]
    [InlineData("blocked")]
    [InlineData("eur")]
    public async Task Pay_FromWrongCard_IsRejected(string kind)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted);
        var (card, message) = kind switch
        {
            "others" => (fixture.RequesterCard, TransactionService.CardNotFound),
            "blocked" => (await TestCards.AddAsync(fixture.Context, fixture.Payer, 100m, CardStatusCodes.Blocked, last4: "4444"),
                TransactionService.CardNotActive("4444")),
            _ => (await TestCards.AddAsync(fixture.Context, fixture.Payer, 100m, currencyCode: CurrencyCodes.EUR, last4: "5555"),
                TransactionService.CurrencyMismatch(CurrencyCodes.BAM)),
        };
        fixture.Context.ChangeTracker.Clear();

        var exception = await Assert.ThrowsAsync<ValidationException>(() =>
            fixture.Service.PayMoneyRequestAsync(request.Id, From(card)));

        Assert.Equal([message], exception.Errors["fromCardId"]);
        Assert.Equal(MoneyRequestStatus.Accepted, (await fixture.ReloadAsync(request)).Status);
    }

    // Podnosilac je u međuvremenu ostao bez aktivne kartice u valuti zahtjeva ili mu je račun blokiran. Poruka je ista
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Pay_WhenRequesterCannotReceive_LeavesRequestAccepted(bool blockAccount)
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted);
        if (blockAccount)
        {
            var requester = await fixture.Context.Users.SingleAsync(u => u.Id == fixture.Requester.Id);
            requester.IsActive = false;
        }
        else
        {
            var card = await fixture.Context.Cards.SingleAsync(c => c.Id == fixture.RequesterCard.Id);
            card.CardStatusId = await fixture.Context.CardStatuses.Where(s => s.Code == CardStatusCodes.Blocked)
                .Select(s => s.Id).SingleAsync();
        }

        await fixture.Context.SaveChangesAsync();
        fixture.Context.ChangeTracker.Clear();

        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            fixture.Service.PayMoneyRequestAsync(request.Id, From(fixture.PayerCard)));

        Assert.Equal(TransactionService.RequesterCannotReceive(CurrencyCodes.BAM), exception.Message);
        await AssertNothingChangedAsync(fixture, request, MoneyRequestStatus.Accepted);
    }

    [Fact]
    public async Task Pay_ByBlockedPayer_IsForbidden()
    {
        var fixture = await NewFixtureAsync();
        var request = await fixture.AddAsync(MoneyRequestStatus.Accepted);
        var payer = await fixture.Context.Users.SingleAsync(u => u.Id == fixture.Payer.Id);
        payer.IsActive = false;
        await fixture.Context.SaveChangesAsync();
        fixture.Context.ChangeTracker.Clear();

        await Assert.ThrowsAsync<ForbiddenException>(() =>
            fixture.Service.PayMoneyRequestAsync(request.Id, From(fixture.PayerCard)));
        await AssertNothingChangedAsync(fixture, request, MoneyRequestStatus.Accepted);
    }
}
