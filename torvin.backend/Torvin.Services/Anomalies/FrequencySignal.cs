namespace Torvin.Services.Anomalies;

// Učestalost: koliko troškova je korisnik napravio u zadnjih 60 minuta prema svom dnevnom prosjeku (najmanje 1 dnevno).
// Tri puta više u jednom satu nego inače u cijelom danu je 1
public sealed class FrequencySignal : IAnomalySignal
{
    public const int HistoryDays = 90;
    public const decimal FullScoreFactor = 3m;

    public decimal Score(AnomalyInput input)
    {
        var history = input.History;
        var dailyAverage = history.IsColdStart ? 1m : Math.Max(1m, (decimal)history.Count / HistoryDays);
        return AmountSignal.Clamp(history.RecentCount / (FullScoreFactor * dailyAverage));
    }
}
