using Microsoft.EntityFrameworkCore;
using Torvin.Services.Anomalies;
using Torvin.Services.Database;

namespace Torvin.Worker.Anomalies;

// Anomalija za jednu knjiženu transakciju: AnomalyDetector računa skor, zapis se snima uvijek (admin vidi i skorove
// ispod praga), a iznad praga pošiljalac dobija notifikaciju u istom snimanju. Jedan zapis po transakciji (unique FK) je
// i idempotentnost, pa ponovljena poruka ne radi ništa. Kartica se ne blokira automatski
public sealed class AnomalyChecker(TorvinDbContext context, AnomalyDetector detector, ILogger<AnomalyChecker> logger)
{
    // Vraća false samo kad transakcija ne postoji (poruka ide u red neisporučenih)
    public async Task<bool> CheckAsync(int transactionId, Guid messageId, CancellationToken cancellationToken)
    {
        var transaction = await context.Transactions.AsNoTracking()
            .Include(t => t.TransactionType).Include(t => t.Currency).Include(t => t.ReceiverUser)
            .FirstOrDefaultAsync(t => t.Id == transactionId, cancellationToken);
        if (transaction is null)
        {
            logger.LogError("Poruka {MessageId}: transakcija {TransactionId} ne postoji, poruka ide u red neisporučenih.",
                messageId, transactionId);
            return false;
        }

        if (await context.TransactionAnomalies.AnyAsync(a => a.TransactionId == transactionId, cancellationToken))
        {
            logger.LogInformation("Poruka {MessageId}: anomalija transakcije {TransactionId} je već izračunata.", messageId,
                transactionId);
            return true;
        }

        var anomaly = await detector.DetectAsync(context, transaction, transaction.TransactionType.Code, cancellationToken);
        if (anomaly is null)
        {
            return true;
        }

        context.TransactionAnomalies.Add(anomaly);

        // Notifikacija nema SourceMessageId: isti TransactionCompleted čitaju i notifikacije o prenosu
        if (anomaly.IsAnomaly)
        {
            context.Notifications.Add(AnomalyDetector.NotificationFor(transaction, anomaly).ToNotification(null));
        }

        await context.SaveChangesAsync(cancellationToken);
        logger.LogInformation("Transakcija {TransactionId}: skor anomalije {Score}, anomalija: {IsAnomaly}.", transactionId,
            anomaly.Score, anomaly.IsAnomaly);
        return true;
    }
}
