using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Notifikacije iz ReversalDecided: kome idu, naslov i tekst, idempotentnost i red neisporučenih
public class ReversalDecidedHandlerTests
{
    private sealed record Setup(TorvinDbContext Context, User Sender, User Receiver, Transaction Original,
        ReversalRequest Request);

    // Pošiljalac (kartica 1111) poslao je primaocu (kartica 2222) 1.245 BAM, pa traži poništenje
    private static async Task<Setup> NewAsync(ReversalRequestStatus status, string? decisionReason = null)
    {
        var context = await NewContextAsync();
        var sender = await TestUsers.AddAsync(context, "posiljalac", AppRoles.User);
        var receiver = await TestUsers.AddAsync(context, "primalac", AppRoles.User);
        var senderCard = await TestCards.AddAsync(context, sender, 0m, last4: "1111");
        var receiverCard = await TestCards.AddAsync(context, receiver, 0m, last4: "2222");
        var original = await TestTransactions.AddAsync(context, senderCard, receiverCard, 1245m);
        var request = new ReversalRequest
        {
            TransactionId = original.Id,
            RequestedByUserId = sender.Id,
            Reason = "Greškom sam poslao pogrešnoj osobi.",
            Status = status,
            DecisionReason = decisionReason,
        };
        context.ReversalRequests.Add(request);
        await context.SaveChangesAsync();
        return new Setup(context, sender, receiver, original, request);
    }

    private static ReversalDecided Decided(ReversalRequest request, ReversalRequestStatus status) =>
        new(Guid.NewGuid(), request.Id, status);

    [Fact]
    public async Task Approved_NotifiesRequesterAndReceiverOfOriginal()
    {
        var setup = await NewAsync(ReversalRequestStatus.Approved);

        Assert.True(await ReversalHandler(setup.Context).HandleAsync(
            Body(Decided(setup.Request, ReversalRequestStatus.Approved)), "id", default));

        var notifications = await setup.Context.Notifications.AsNoTracking().OrderBy(n => n.Id).ToListAsync();
        Assert.Equal(2, notifications.Count);
        Assert.All(notifications, n =>
        {
            Assert.Equal(NotificationType.TransactionReversed, n.Type);
            Assert.Equal(setup.Request.Id, n.RelatedEntityId);
        });

        var requester = notifications.Single(n => n.UserId == setup.Sender.Id);
        Assert.Equal("Poništenje odobreno", requester.Title);
        Assert.Equal($"Transakcija {setup.Original.ReferenceNumber} je poništena i 1.245,00 BAM je vraćeno na vašu karticu.",
            requester.Message);

        var receiver = notifications.Single(n => n.UserId == setup.Receiver.Id);
        Assert.Equal("Transakcija poništena", receiver.Title);
        Assert.Equal($"Administrator je poništio transakciju {setup.Original.ReferenceNumber}. Sa kartice •••• 2222 skinuto je 1.245,00 BAM.",
            receiver.Message);
    }

    // Upute: odbijanje ima razlog i šalje notifikaciju. Primalac ne dobija ništa, jer se njemu ništa nije desilo
    [Fact]
    public async Task Rejected_NotifiesOnlyRequester_WithReason()
    {
        var setup = await NewAsync(ReversalRequestStatus.Rejected, "Primalac je dostavio dokaz o usluzi.");

        Assert.True(await ReversalHandler(setup.Context).HandleAsync(
            Body(Decided(setup.Request, ReversalRequestStatus.Rejected)), "id", default));

        var notification = await setup.Context.Notifications.AsNoTracking().SingleAsync();
        Assert.Equal(setup.Sender.Id, notification.UserId);
        Assert.Equal("Poništenje odbijeno", notification.Title);
        Assert.Equal($"Zahtjev za poništenje transakcije {setup.Original.ReferenceNumber} je odbijen. Razlog: Primalac je dostavio dokaz o usluzi.",
            notification.Message);
    }

    [Fact]
    public async Task SameMessageTwice_WritesOnce()
    {
        var setup = await NewAsync(ReversalRequestStatus.Approved);
        var body = Body(Decided(setup.Request, ReversalRequestStatus.Approved));
        var handler = ReversalHandler(setup.Context);

        await handler.HandleAsync(body, "id", default);
        await handler.HandleAsync(body, "id", default);

        Assert.Equal(2, await setup.Context.Notifications.CountAsync());
    }

    // API šalje samo odluke, a odbijanje uvijek s obrazloženjem. Sve drugo je greška i ne potvrđuje se tiho
    [Theory]
    [InlineData(ReversalRequestStatus.Pending)]
    [InlineData(ReversalRequestStatus.Cancelled)]
    public async Task NonDecisionStatus_GoesToDeadLetter(ReversalRequestStatus status)
    {
        var setup = await NewAsync(status);

        Assert.False(await ReversalHandler(setup.Context).HandleAsync(Body(Decided(setup.Request, status)), "id", default));
        Assert.False(await setup.Context.Notifications.AnyAsync());
    }

    [Fact]
    public async Task RejectedWithoutReason_GoesToDeadLetter()
    {
        var setup = await NewAsync(ReversalRequestStatus.Rejected);

        Assert.False(await ReversalHandler(setup.Context).HandleAsync(
            Body(Decided(setup.Request, ReversalRequestStatus.Rejected)), "id", default));
        Assert.False(await setup.Context.Notifications.AnyAsync());
    }

    [Fact]
    public async Task MissingRequest_OrInvalidBody_GoesToDeadLetter()
    {
        var context = await NewContextAsync();
        var missing = new ReversalDecided(Guid.NewGuid(), 9999, ReversalRequestStatus.Approved);

        Assert.False(await ReversalHandler(context).HandleAsync(Body(missing), "id", default));
        Assert.False(await ReversalHandler(context).HandleAsync(Invalid(), "id", default));
    }
}
