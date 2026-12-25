using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Zahtjevi za novac nad pravim SQL Serverom: dvije akcije nad istim zahtjevom u isto vrijeme (Status kao concurrency
// token) i dva slanja prema istoj osobi (filtrirani unique indeks). Baza u memoriji ne provjerava ni jedno ni drugo
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class MoneyRequestSqlServerTests(SqlServerFixture database)
{
    private sealed class TestCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static TransactionService Transactions(TorvinDbContext context, int userId) =>
        new(context, new TestCurrentUser(userId), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

    private static MoneyRequestService Requests(TorvinDbContext context, int userId) =>
        new(context, new TestCurrentUser(userId), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<MoneyRequestService>.Instance);

    // Podnosilac s karticom 1111 (0 BAM), platilac s dvije kartice 2222 i 3333 (po 100 BAM) i zahtjev od 40 BAM
    private async Task<(int RequesterId, int PayerId, int FirstCardId, int SecondCardId, int RequestId)> SetupAsync(
        MoneyRequestStatus status)
    {
        await using var context = database.CreateContext();
        var requester = await TestUsers.AddAsync(context, $"req.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var payer = await TestUsers.AddAsync(context, $"pay.{Guid.NewGuid():N}"[..30], AppRoles.User);
        await TestCards.AddAsync(context, requester, 0m, isDefault: true, last4: "1111");
        var first = await TestCards.AddAsync(context, payer, 100m, isDefault: true, last4: "2222");
        var second = await TestCards.AddAsync(context, payer, 100m, last4: "3333");
        var request = new MoneyRequest
        {
            RequesterUserId = requester.Id,
            PayerUserId = payer.Id,
            Amount = 40m,
            CurrencyId = first.CurrencyId,
            Status = status,
        };
        context.MoneyRequests.Add(request);
        await context.SaveChangesAsync();
        return (requester.Id, payer.Id, first.Id, second.Id, request.Id);
    }

    private async Task<(MoneyRequestStatus Status, int? TransactionId, int Transactions)> StateAsync(int requestId,
        int payerId)
    {
        await using var context = database.CreateContext();
        var request = await context.MoneyRequests.SingleAsync(r => r.Id == requestId);
        var transactions = await context.Transactions.CountAsync(t => t.SenderUserId == payerId);
        return (request.Status, request.TransactionId, transactions);
    }

    private async Task<decimal> BalanceAsync(int cardId)
    {
        await using var context = database.CreateContext();
        return await context.Cards.Where(c => c.Id == cardId).Select(c => c.Balance).SingleAsync();
    }

    [Fact]
    public async Task TwoPaymentsFromDifferentCards_PayOnlyOnce()
    {
        var (_, payerId, firstId, secondId, requestId) = await SetupAsync(MoneyRequestStatus.Accepted);

        // Oba plaćanja pročitaju zahtjev kao prihvaćen, a drugo se snimi prvo. Kartice su različite, pa RowVersion
        // kartice ne pomaže: bez tokena na Statusu zahtjev bi bio plaćen dvaput
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Transactions(other, payerId).PayMoneyRequestAsync(requestId, new MoneyRequestPayRequest { FromCardId = secondId });
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Transactions(context, payerId).PayMoneyRequestAsync(requestId, new MoneyRequestPayRequest { FromCardId = firstId }));

        Assert.Equal(MoneyRequestService.Conflict, exception.Message);
        var (status, transactionId, transactions) = await StateAsync(requestId, payerId);
        Assert.Equal(MoneyRequestStatus.Paid, status);
        Assert.NotNull(transactionId);
        Assert.Equal(1, transactions);
        Assert.Equal(100m, await BalanceAsync(firstId));
        Assert.Equal(60m, await BalanceAsync(secondId));
    }

    [Fact]
    public async Task PaymentAndCancellationAtSameTime_OnlyOneWins()
    {
        var (requesterId, payerId, firstId, _, requestId) = await SetupAsync(MoneyRequestStatus.Accepted);

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Requests(other, requesterId).CancelAsync(requestId);
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Transactions(context, payerId).PayMoneyRequestAsync(requestId, new MoneyRequestPayRequest { FromCardId = firstId }));

        Assert.Equal(MoneyRequestService.Conflict, exception.Message);
        var (status, transactionId, transactions) = await StateAsync(requestId, payerId);
        Assert.Equal(MoneyRequestStatus.Cancelled, status);
        Assert.Null(transactionId);
        Assert.Equal(0, transactions);
        Assert.Equal(100m, await BalanceAsync(firstId));
    }

    // Zahtjev je plaćen dok je admin držao staro stanje: otkazivanje ne prolazi i novac ostaje kod podnosioca
    [Fact]
    public async Task PaymentAndAdminCancellationAtSameTime_OnlyOneWins()
    {
        var (requesterId, payerId, firstId, _, requestId) = await SetupAsync(MoneyRequestStatus.Accepted);

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Transactions(other, payerId).PayMoneyRequestAsync(requestId, new MoneyRequestPayRequest { FromCardId = firstId });
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => Requests(context, requesterId)
            .CancelByAdminAsync(requestId, new AdminCancelRequest { Reason = "Prijava prevare" }));

        Assert.Equal(MoneyRequestService.Conflict, exception.Message);
        var (status, transactionId, transactions) = await StateAsync(requestId, payerId);
        Assert.Equal((MoneyRequestStatus.Paid, 1), (status, transactions));
        Assert.NotNull(transactionId);
    }

    [Fact]
    public async Task TwoRequestsToSamePersonAtSameTime_OnlyOneIsOpen()
    {
        var (requesterId, payerId, firstId, _, requestId) = await SetupAsync(MoneyRequestStatus.Paid);
        int currencyId;
        await using (var setup = database.CreateContext())
        {
            currencyId = await setup.Cards.Where(c => c.Id == firstId).Select(c => c.CurrencyId).SingleAsync();
        }

        var ask = new MoneyRequestInsertRequest { PayerUserId = payerId, Amount = 15m, CurrencyId = currencyId };

        // Oba slanja prođu servisnu provjeru, a drugo se snimi prvo. Prvo tada odbije unique indeks
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Requests(other, requesterId).CreateAsync(ask);
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => Requests(context, requesterId).CreateAsync(ask));

        Assert.Equal(MoneyRequestService.AlreadyOpen, exception.Message);
        await using var check = database.CreateContext();
        Assert.Equal(1, await check.MoneyRequests.CountAsync(r => r.RequesterUserId == requesterId
            && r.PayerUserId == payerId && r.Id != requestId));
    }
}
