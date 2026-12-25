extern alias worker;

using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using worker::Torvin.Worker.Anomalies;
using worker::Torvin.Worker.Consumers;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Worker: zapis anomalije za svaku analiziranu transakciju, notifikacija samo iznad praga, jednom po transakciji
public class AnomalyCheckerTests
{
    private static readonly DateTime Now = new(2026, 6, 10, 14, 0, 0, DateTimeKind.Utc);

    private sealed record Setup(TorvinDbContext Context, User Me, Card Card, Card Friend, Card Stranger);

    // Obrazac: 10 troškova po 100 prijatelju, danju
    private static async Task<Setup> SetupAsync()
    {
        var context = await NewContextAsync();
        var me = await TestUsers.AddAsync(context, "ja", AppRoles.User);
        var friend = await TestUsers.AddAsync(context, "prijatelj", AppRoles.User);
        var stranger = await TestUsers.AddAsync(context, "nepoznat", AppRoles.User);
        var card = await TestCards.AddAsync(context, me, 10000m, last4: "1111");
        var friendCard = await TestCards.AddAsync(context, friend, 0m, last4: "2222");
        var strangerCard = await TestCards.AddAsync(context, stranger, 0m, last4: "3333");
        for (var day = 1; day <= 10; day++)
        {
            await TestTransactions.AddAsync(context, card, friendCard, 100m, createdAt: Now.AddDays(-day));
        }

        return new Setup(context, me, card, friendCard, strangerCard);
    }

    private static AnomalyChecker Checker(TorvinDbContext context) =>
        new(context, TestAnomalies.Detector(), NullLogger<AnomalyChecker>.Instance);

    [Fact]
    public async Task UnusualTransaction_IsRecorded_AndNotified()
    {
        var s = await SetupAsync();
        var night = new DateTime(2026, 6, 10, 1, 14, 0, DateTimeKind.Utc);
        var transaction = await TestTransactions.AddAsync(s.Context, s.Card, s.Stranger, 2500m, createdAt: night);

        Assert.True(await Checker(s.Context).CheckAsync(transaction.Id, Guid.NewGuid(), default));

        var anomaly = await s.Context.TransactionAnomalies.AsNoTracking().SingleAsync();
        Assert.Equal((true, 0.80m, 0.40m, 0.15m, 0.25m),
            (anomaly.IsAnomaly, anomaly.Score, anomaly.AmountScore, anomaly.TimeScore, anomaly.RecipientScore));
        var notification = await s.Context.Notifications.AsNoTracking().SingleAsync();
        Assert.Equal((s.Me.Id, NotificationType.Anomaly, transaction.Id, (Guid?)null),
            (notification.UserId, notification.Type, notification.RelatedEntityId, notification.SourceMessageId));
        Assert.Equal("Neuobičajena transakcija: 2.500,00 BAM novom primaocu (Test nepoznat) u 03:14. Ako niste vi, blokirajte karticu.",
            notification.Message);
    }

    [Fact]
    public async Task UsualTransaction_IsRecorded_WithoutNotification()
    {
        var s = await SetupAsync();
        var transaction = await TestTransactions.AddAsync(s.Context, s.Card, s.Friend, 100m, createdAt: Now);

        Assert.True(await Checker(s.Context).CheckAsync(transaction.Id, Guid.NewGuid(), default));

        Assert.False((await s.Context.TransactionAnomalies.AsNoTracking().SingleAsync()).IsAnomaly);
        Assert.False(await s.Context.Notifications.AnyAsync());
    }

    // Ista poruka dvaput kroz handler: jedan zapis i jedna notifikacija
    [Fact]
    public async Task SameMessageTwice_RecordsOnce()
    {
        var s = await SetupAsync();
        var transaction = await TestTransactions.AddAsync(s.Context, s.Card, s.Stranger, 2500m,
            createdAt: new DateTime(2026, 6, 10, 1, 0, 0, DateTimeKind.Utc));
        var handler = new TransactionAnomalyHandler(s.Context, Checker(s.Context), Retry(),
            NullLogger<TransactionAnomalyHandler>.Instance);
        var body = Body(new TransactionCompleted(Guid.NewGuid(), transaction.Id, s.Me.Id, s.Stranger.UserId, 2500m,
            CurrencyCodes.BAM, null, transaction.CreatedAt));

        Assert.True(await handler.HandleAsync(body, "id", default));
        Assert.True(await handler.HandleAsync(body, "id", default));

        Assert.Equal(1, await s.Context.TransactionAnomalies.CountAsync());
        Assert.Equal(1, await s.Context.Notifications.CountAsync());
    }

    // Trajni nalog je zakazao sam korisnik, a prenos između mojih kartica i dopuna nisu trošak, pa se ne ocjenjuju. Nepostojeća
    // transakcija ide u red neisporučenih
    [Fact]
    public async Task StandingOrderOwnTransferAndTopUp_AreSkipped_AndMissingTransactionIsNotAcknowledged()
    {
        var s = await SetupAsync();
        var order = await TestTransactions.AddAsync(s.Context, s.Card, s.Stranger, 2500m, TransactionTypeCodes.StandingOrder,
            createdAt: Now);
        var mySecond = await TestCards.AddAsync(s.Context, s.Me, 0m, last4: "4444");
        var own = await TestTransactions.AddAsync(s.Context, s.Card, mySecond, 2500m, TransactionTypeCodes.OwnCardTransfer,
            createdAt: Now);
        var topUp = await TestTransactions.AddAsync(s.Context, s.Card, s.Card, 2500m, TransactionTypeCodes.TopUp, createdAt: Now);

        Assert.True(await Checker(s.Context).CheckAsync(order.Id, Guid.NewGuid(), default));
        Assert.True(await Checker(s.Context).CheckAsync(own.Id, Guid.NewGuid(), default));
        Assert.True(await Checker(s.Context).CheckAsync(topUp.Id, Guid.NewGuid(), default));
        Assert.False(await Checker(s.Context).CheckAsync(9999, Guid.NewGuid(), default));
        Assert.False(await s.Context.TransactionAnomalies.AnyAsync());
    }
}
