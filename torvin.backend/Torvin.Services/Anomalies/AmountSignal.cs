namespace Torvin.Services.Anomalies;

// Iznos prema korisnikovom prosjeku: z-skor (koliko standardnih devijacija je iznos iznad prosjeka), 3 i više je 1.
// Devijacija je najmanje 10 % prosjeka i 1, da korisnik s uvijek istim iznosom ne dobije anomaliju za malo veći iznos.
// Bez obrasca (hladni start) iznos se poredi s apsolutnim pragom od 1.000
public sealed class AmountSignal : IAnomalySignal
{
    public const decimal FullScoreZ = 3m;
    public const decimal ColdStartAmount = 1000m;

    public decimal Score(AnomalyInput input)
    {
        var history = input.History;
        if (history.IsColdStart)
        {
            return Clamp(input.Amount / ColdStartAmount);
        }

        var deviation = Math.Max(history.StandardDeviation, Math.Max(history.Mean * 0.1m, 1m));
        var z = (input.Amount - history.Mean) / deviation;
        return Clamp(z / FullScoreZ);
    }

    internal static decimal Clamp(decimal value) => Math.Clamp(value, 0m, 1m);
}
