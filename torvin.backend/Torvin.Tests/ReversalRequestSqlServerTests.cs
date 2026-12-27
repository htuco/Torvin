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

// Poništenja nad pravim SQL Serverom: dvije odluke o istom zahtjevu u isto vrijeme (Status kao concurrency token) i
// dva zahtjeva za istu transakciju (filtrirani unique indeks). Baza u memoriji ne provjerava ni jedno ni drugo
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class ReversalRequestSqlServerTests(SqlServerFixture database)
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

    private static ReversalRequestService Reversals(TorvinDbContext context, int userId) =>
        new(context, new TestCurrentUser(userId), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<ReversalRequestService>.Instance);

    private static readonly ReversalRequestInsertRequest Ask = new() { Reason = "Greškom sam poslao pogrešnoj osobi." };

    // Pošiljalac (kartica 1111, 60 BAM) poslao je primaocu (kartica 2222, 140 BAM) 40 BAM. Zahtjev je opcionalan
    private async Task<(int SenderId, int AdminId, int SenderCardId, int ReceiverCardId, int TransactionId, int RequestId)>
        SetupAsync(bool withRequest = true)
    {
        await using var context = database.CreateContext();
        var sender = await TestUsers.AddAsync(context, $"snd.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var receiver = await TestUsers.AddAsync(context, $"rcv.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var admin = await TestUsers.AddAsync(context, $"adm.{Guid.NewGuid():N}"[..30], AppRoles.Admin);
        var senderCard = await TestCards.AddAsync(context, sender, 60m, isDefault: true, last4: "1111");
        var receiverCard = await TestCards.AddAsync(context, receiver, 140m, isDefault: true, last4: "2222");
        var transaction = await TestTransactions.AddAsync(context, senderCard, receiverCard, 40m);
        var requestId = 0;
        if (withRequest)
        {
            var request = new ReversalRequest
            {
                TransactionId = transaction.Id,
                RequestedByUserId = sender.Id,
                Reason = Ask.Reason!,
            };
            context.ReversalRequests.Add(request);
            await context.SaveChangesAsync();
            requestId = request.Id;
        }

        return (sender.Id, admin.Id, senderCard.Id, receiverCard.Id, transaction.Id, requestId);
    }

    private async Task<(ReversalRequestStatus Status, int Corrections, decimal SenderBalance, decimal ReceiverBalance)>
        StateAsync(int requestId, int transactionId, int senderCardId, int receiverCardId)
    {
        await using var context = database.CreateContext();
        var status = await context.ReversalRequests.Where(r => r.Id == requestId).Select(r => r.Status).SingleAsync();
        var corrections = await context.Transactions.CountAsync(t => t.OriginalTransactionId == transactionId);
        var senderBalance = await context.Cards.Where(c => c.Id == senderCardId).Select(c => c.Balance).SingleAsync();
        var receiverBalance = await context.Cards.Where(c => c.Id == receiverCardId).Select(c => c.Balance).SingleAsync();
        return (status, corrections, senderBalance, receiverBalance);
    }

    // Razlog od 500 znakova uz prefiks ide i u opis audit zapisa, pa kolona mora primiti oba
    [Fact]
    public async Task LongestReasons_AreSaved_OnRequestAndRejection()
    {
        var setup = await SetupAsync(withRequest: false);
        var reason = new string('x', ReversalRequestInsertRequest.ReasonMaxLength);

        await using var context = database.CreateContext();
        var request = await Reversals(context, setup.SenderId)
            .CreateAsync(setup.TransactionId, new ReversalRequestInsertRequest { Reason = reason });
        await using var adminContext = database.CreateContext();
        await Reversals(adminContext, setup.AdminId).RejectAsync(request.Id, new ReversalRejectRequest { Reason = reason });

        var saved = await adminContext.ReversalRequests.AsNoTracking().SingleAsync(r => r.Id == request.Id);
        Assert.Equal((ReversalRequestStatus.Rejected, reason), (saved.Status, saved.DecisionReason));
    }

    [Fact]
    public async Task TwoApprovalsAtSameTime_ReturnMoneyOnce()
    {
        var (_, adminId, senderCardId, receiverCardId, transactionId, requestId) = await SetupAsync();

        // Oba odobravanja pročitaju zahtjev kao Pending, a drugo se snimi prvo. Prvo tada padne na Statusu zahtjeva
        // (i na RowVersion istih kartica), pa se povrat knjiži jednom
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Transactions(other, adminId).ApproveReversalAsync(requestId);
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Transactions(context, adminId).ApproveReversalAsync(requestId));

        Assert.Equal(ReversalRequestService.Conflict, exception.Message);
        var (status, corrections, senderBalance, receiverBalance) =
            await StateAsync(requestId, transactionId, senderCardId, receiverCardId);
        Assert.Equal(ReversalRequestStatus.Approved, status);
        Assert.Equal(1, corrections);
        Assert.Equal(100m, senderBalance);
        Assert.Equal(100m, receiverBalance);
    }

    [Fact]
    public async Task ApprovalAndCancellationAtSameTime_OnlyOneWins()
    {
        var (senderId, adminId, senderCardId, receiverCardId, transactionId, requestId) = await SetupAsync();

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Reversals(other, senderId).CancelAsync(requestId);
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Transactions(context, adminId).ApproveReversalAsync(requestId));

        Assert.Equal(ReversalRequestService.Conflict, exception.Message);
        var (status, corrections, senderBalance, receiverBalance) =
            await StateAsync(requestId, transactionId, senderCardId, receiverCardId);
        Assert.Equal(ReversalRequestStatus.Cancelled, status);
        Assert.Equal(0, corrections);
        Assert.Equal(60m, senderBalance);
        Assert.Equal(140m, receiverBalance);
    }

    [Fact]
    public async Task TwoRequestsForSameTransactionAtSameTime_OnlyOneIsSaved()
    {
        var (senderId, _, _, _, transactionId, _) = await SetupAsync(withRequest: false);

        // Oba zahtjeva prođu servisnu provjeru, a drugi se snimi prvo. Prvi tada odbije unique indeks
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Reversals(other, senderId).CreateAsync(transactionId, Ask);
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Reversals(context, senderId).CreateAsync(transactionId, Ask));

        Assert.Equal(ReversalRequestService.AlreadyRequested, exception.Message);
        await using var check = database.CreateContext();
        Assert.Equal(1, await check.ReversalRequests.CountAsync(r => r.TransactionId == transactionId));
        Assert.Equal(1, await check.AuditLogs.CountAsync(a => a.Action == AuditActions.ReversalRequested
            && a.ActorUserId == senderId));
    }

    // Indeks ne broji otkazane: poslije otkazanog, novi zahtjev za istu transakciju se snima
    [Fact]
    public async Task NewRequestAfterCancelled_IsSaved()
    {
        var (senderId, _, _, _, transactionId, requestId) = await SetupAsync();
        await using (var context = database.CreateContext())
        {
            await Reversals(context, senderId).CancelAsync(requestId);
        }

        await using (var context = database.CreateContext())
        {
            await Reversals(context, senderId).CreateAsync(transactionId, Ask);
        }

        await using var check = database.CreateContext();
        Assert.Equal(2, await check.ReversalRequests.CountAsync(r => r.TransactionId == transactionId));
    }
}
