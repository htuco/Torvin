namespace Torvin.Services.Anomalies;

// Obrazac korisnika iz zadnjih 90 dana prije transakcije, kao agregati iz baze (jedan upit, bez učitavanja transakcija):
// broj troškova, zbir iznosa i zbir kvadrata (za prosjek i standardnu devijaciju), broj u zadnjih 60 minuta, broj u
// istom satu dana (±1 sat) i broj prema istom primaocu
public sealed record AnomalyHistory(
    int Count,
    decimal AmountSum,
    decimal AmountSquareSum,
    int RecentCount,
    int SameHourCount,
    int ToRecipientCount)
{
    public static readonly AnomalyHistory Empty = new(0, 0, 0, 0, 0, 0);

    // Manje troškova od ovoga nije obrazac (hladni start)
    public const int MinCount = 5;

    public bool IsColdStart => Count < MinCount;

    public decimal Mean => Count == 0 ? 0 : AmountSum / Count;

    // Varijansa iz zbirova: prosjek kvadrata minus kvadrat prosjeka. Zaokruživanje može dati malo ispod nule
    public decimal StandardDeviation => Count == 0
        ? 0
        : (decimal)Math.Sqrt((double)Math.Max(0, AmountSquareSum / Count - Mean * Mean));
}
