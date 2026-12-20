namespace Torvin.Services.Anomalies;

// Vrijeme: udio korisnikovih troškova u istom satu dana (±1 sat). Ispod 5 % je sat u kojem korisnik skoro nikad ne
// šalje, a što je udio manji, signal je jači. Bez obrasca (hladni start) se ne zna šta je uobičajeno, pa je 0
public sealed class TimeSignal : IAnomalySignal
{
    public const decimal RareShare = 0.05m;

    public decimal Score(AnomalyInput input)
    {
        var history = input.History;
        if (history.IsColdStart)
        {
            return 0m;
        }

        var share = (decimal)history.SameHourCount / history.Count;
        return share >= RareShare ? 0m : 1m - share / RareShare;
    }
}
