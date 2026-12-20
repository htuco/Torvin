using System.Globalization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Torvin.Model.Constants;
using Torvin.Services.Budgets;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Notifications;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Anomalies;

// Detekcija anomalija: obrazac korisnika iz baze (jedan upit), četiri signala i ponderisani skor. Ne zna za RabbitMQ:
// zove ga Worker za svaku knjiženu transakciju, a seed za demo podatke. Algoritam je opisan u recommender-dokumentacija.md
public sealed class AnomalyDetector(IOptions<AnomalyOptions> options)
{
    public static readonly TimeSpan HistoryWindow = TimeSpan.FromDays(FrequencySignal.HistoryDays);
    public static readonly TimeSpan RecentWindow = TimeSpan.FromMinutes(60);

    // Analiziraju se troškovi koje korisnik pokreće u tom trenutku. Trajni nalog je zakazao sam korisnik, pa ulazi u
    // obrazac, ali se ne ocjenjuje
    public static readonly IReadOnlyList<string> AnalyzedTypes = [TransactionTypeCodes.Transfer, TransactionTypeCodes.MoneyRequest];

    private static readonly IAnomalySignal Amount = new AmountSignal();
    private static readonly IAnomalySignal Frequency = new FrequencySignal();
    private static readonly IAnomalySignal Time = new TimeSignal();
    private static readonly IAnomalySignal Recipient = new RecipientSignal();

    public AnomalyResult Evaluate(AnomalyInput input)
    {
        var o = options.Value;
        var totalWeight = o.WeightAmount + o.WeightFrequency + o.WeightTime + o.WeightRecipient;
        var amount = o.WeightAmount * Amount.Score(input) / totalWeight;
        var frequency = o.WeightFrequency * Frequency.Score(input) / totalWeight;
        var time = o.WeightTime * Time.Score(input) / totalWeight;
        var recipient = o.WeightRecipient * Recipient.Score(input) / totalWeight;
        var score = amount + frequency + time + recipient;

        // Odluka se donosi nad skorom zaokruženim kao u bazi (2 decimale), da sačuvan skor i oznaka uvijek odgovaraju
        return new AnomalyResult(score, amount, frequency, time, recipient, Round(score) >= o.Threshold);
    }

    // Obrazac pošiljaoca prije transakcije: troškovi (kao u budžetu) u valuti transakcije u zadnjih 90 dana, bez nje same. Svi brojevi su
    // agregati jednog GroupBy upita, pa se transakcije ne učitavaju u memoriju. Sat se poredi u UTC-u s prozorom ±1 sat,
    // koji pokriva i pomak ljetnog vremena
    public static async Task<AnomalyHistory> LoadHistoryAsync(TorvinDbContext context, Transaction transaction,
        CancellationToken cancellationToken)
    {
        var to = transaction.CreatedAt;
        var from = to - HistoryWindow;
        var recentFrom = to - RecentWindow;
        var hour = to.Hour;
        int[] hours = [(hour + 23) % 24, hour, (hour + 1) % 24];

        var history = await context.Transactions.AsNoTracking()
            .Where(t => t.SenderUserId == transaction.SenderUserId && t.Id != transaction.Id
                && t.CurrencyId == transaction.CurrencyId
                && t.TransactionStatus.Code == TransactionStatusCodes.Completed
                && BudgetMath.SpendingTypes.Contains(t.TransactionType.Code)
                && t.CreatedAt >= from && t.CreatedAt <= to)
            .GroupBy(t => 1)
            .Select(g => new AnomalyHistory(
                g.Count(),
                g.Sum(t => t.Amount),
                g.Sum(t => t.Amount * t.Amount),
                g.Count(t => t.CreatedAt >= recentFrom),
                g.Count(t => hours.Contains(t.CreatedAt.Hour)),
                g.Count(t => t.ReceiverUserId == transaction.ReceiverUserId)))
            .FirstOrDefaultAsync(cancellationToken);
        return history ?? AnomalyHistory.Empty;
    }

    // Zapis anomalije za transakciju (nije snimljen). Null kad se transakcija ne analizira
    public async Task<TransactionAnomaly?> DetectAsync(TorvinDbContext context, Transaction transaction, string typeCode,
        CancellationToken cancellationToken)
    {
        if (!AnalyzedTypes.Contains(typeCode))
        {
            return null;
        }

        var history = await LoadHistoryAsync(context, transaction, cancellationToken);
        var result = Evaluate(new AnomalyInput(transaction.Amount, history));
        return new TransactionAnomaly
        {
            TransactionId = transaction.Id,
            Score = Round(result.Score),
            AmountScore = Round(result.AmountContribution),
            FrequencyScore = Round(result.FrequencyContribution),
            TimeScore = Round(result.TimeContribution),
            RecipientScore = Round(result.RecipientContribution),
            IsAnomaly = result.IsAnomaly,
        };
    }

    // Notifikacija pošiljaocu za transakciju označenu kao anomalija: iznos, nov primalac (kad je to signal doprinio) i
    // lokalno vrijeme. Transakcija mora imati učitane valutu i primaoca. Koriste je Worker i seed
    public static NotificationDraft NotificationFor(Transaction transaction, TransactionAnomaly anomaly)
    {
        var newRecipient = anomaly.RecipientScore > 0
            ? $"{transaction.ReceiverUser.FirstName} {transaction.ReceiverUser.LastName}"
            : null;
        var localTime = TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(transaction.CreatedAt, DateTimeKind.Utc),
            NextRunCalculator.Zone).ToString("HH:mm", CultureInfo.InvariantCulture);
        return NotificationTemplates.AnomalyDetected(transaction.SenderUserId, transaction.Id,
            NotificationTemplates.Amount(transaction.Amount, transaction.Currency.Code), newRecipient, localTime);
    }

    // Kolone su decimal(5,2)
    internal static decimal Round(decimal value) => Math.Round(value, 2, MidpointRounding.AwayFromZero);
}
