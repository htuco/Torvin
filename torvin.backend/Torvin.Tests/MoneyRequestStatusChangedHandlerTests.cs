using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Notifikacija drugoj strani iz MoneyRequestStatusChanged: kome ide, naslov i tekst, idempotentnost i red neisporučenih
public class MoneyRequestStatusChangedHandlerTests
{
    private static async Task<(TorvinDbContext Context, User Requester, User Payer, MoneyRequest Request)> NewAsync(
        MoneyRequestStatus status, string? note = "Pola računa", string? reason = null)
    {
        var context = await NewContextAsync();
        var requester = await TestUsers.AddAsync(context, "podnosilac", AppRoles.User);
        var payer = await TestUsers.AddAsync(context, "platilac", AppRoles.User);
        var request = new MoneyRequest
        {
            RequesterUserId = requester.Id,
            PayerUserId = payer.Id,
            Amount = 1245m,
            CurrencyId = await context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync(),
            Note = note,
            Status = status,
            RejectionReason = reason,
        };
        context.MoneyRequests.Add(request);
        await context.SaveChangesAsync();
        return (context, requester, payer, request);
    }

    private static MoneyRequestStatusChanged Changed(MoneyRequest request, MoneyRequestStatus? from, MoneyRequestStatus to) =>
        new(Guid.NewGuid(), request.Id, from, to);

    private static async Task<Notification> SingleAsync(TorvinDbContext context) =>
        await context.Notifications.AsNoTracking().SingleAsync();

    [Fact]
    public async Task NewRequest_NotifiesPayer_WithAmountNoteAndRequester()
    {
        var (context, _, payer, request) = await NewAsync(MoneyRequestStatus.Pending);

        Assert.True(await MoneyRequestHandler(context).HandleAsync(
            Body(Changed(request, null, MoneyRequestStatus.Pending)), "id", default));

        var notification = await SingleAsync(context);
        Assert.Equal(payer.Id, notification.UserId);
        Assert.Equal(NotificationType.MoneyRequest, notification.Type);
        Assert.Equal("Novi zahtjev za novac", notification.Title);
        Assert.Equal("Traži se 1.245,00 BAM: Pola računa. Podnosilac: Test podnosilac.", notification.Message);
        Assert.Equal(request.Id, notification.RelatedEntityId);
    }

    [Fact]
    public async Task NewRequestWithoutNote_HasNoEmptyNotePart()
    {
        var (context, _, _, request) = await NewAsync(MoneyRequestStatus.Pending, note: null);

        await MoneyRequestHandler(context).HandleAsync(Body(Changed(request, null, MoneyRequestStatus.Pending)), "id", default);

        Assert.Equal("Traži se 1.245,00 BAM. Podnosilac: Test podnosilac.", (await SingleAsync(context)).Message);
    }

    [Fact]
    public async Task Accepted_NotifiesRequester()
    {
        var (context, requester, _, request) = await NewAsync(MoneyRequestStatus.Accepted);

        await MoneyRequestHandler(context).HandleAsync(
            Body(Changed(request, MoneyRequestStatus.Pending, MoneyRequestStatus.Accepted)), "id", default);

        var notification = await SingleAsync(context);
        Assert.Equal(requester.Id, notification.UserId);
        Assert.Equal("Zahtjev prihvaćen", notification.Title);
        Assert.Equal("Vaš zahtjev za 1.245,00 BAM je prihvaćen. Platilac: Test platilac.", notification.Message);
    }

    // Upute: odbijanje ima razlog i šalje notifikaciju
    [Fact]
    public async Task Rejected_NotifiesRequester_WithReason()
    {
        var (context, requester, _, request) = await NewAsync(MoneyRequestStatus.Rejected, reason: "Nisam bio na večeri.");

        await MoneyRequestHandler(context).HandleAsync(
            Body(Changed(request, MoneyRequestStatus.Pending, MoneyRequestStatus.Rejected)), "id", default);

        var notification = await SingleAsync(context);
        Assert.Equal(requester.Id, notification.UserId);
        Assert.Equal("Zahtjev odbijen", notification.Title);
        Assert.Equal("Vaš zahtjev za 1.245,00 BAM je odbijen. Platilac: Test platilac. Razlog: Nisam bio na večeri.",
            notification.Message);
    }

    [Theory]
    [InlineData(MoneyRequestStatus.Pending)]
    [InlineData(MoneyRequestStatus.Accepted)]
    public async Task Cancelled_NotifiesPayer(MoneyRequestStatus from)
    {
        var (context, _, payer, request) = await NewAsync(MoneyRequestStatus.Cancelled);

        await MoneyRequestHandler(context).HandleAsync(Body(Changed(request, from, MoneyRequestStatus.Cancelled)), "id", default);

        var notification = await SingleAsync(context);
        Assert.Equal(payer.Id, notification.UserId);
        Assert.Equal("Zahtjev otkazan", notification.Title);
        Assert.Equal("Zahtjev za 1.245,00 BAM je otkazan. Podnosilac: Test podnosilac.", notification.Message);
    }

    // Plaćanje obavještava TransactionCompleted, pa poruka o plaćanju ne pravi drugu notifikaciju za isti prenos
    [Fact]
    public async Task Paid_IsAcknowledged_WithoutNotification()
    {
        var (context, _, _, request) = await NewAsync(MoneyRequestStatus.Paid);

        Assert.True(await MoneyRequestHandler(context).HandleAsync(
            Body(Changed(request, MoneyRequestStatus.Accepted, MoneyRequestStatus.Paid)), "id", default));

        Assert.False(await context.Notifications.AnyAsync());
    }

    [Fact]
    public async Task SameMessageTwice_WritesOnce()
    {
        var (context, _, _, request) = await NewAsync(MoneyRequestStatus.Pending);
        var body = Body(Changed(request, null, MoneyRequestStatus.Pending));
        var handler = MoneyRequestHandler(context);

        await handler.HandleAsync(body, "id", default);
        await handler.HandleAsync(body, "id", default);

        Assert.Equal(1, await context.Notifications.CountAsync());
    }

    [Fact]
    public async Task MissingRequest_OrInvalidBody_GoesToDeadLetter()
    {
        var context = await NewContextAsync();
        var missing = new MoneyRequestStatusChanged(Guid.NewGuid(), 9999, null, MoneyRequestStatus.Pending);

        Assert.False(await MoneyRequestHandler(context).HandleAsync(Body(missing), "id", default));
        Assert.False(await MoneyRequestHandler(context).HandleAsync(Invalid(), "id", default));
    }
}
