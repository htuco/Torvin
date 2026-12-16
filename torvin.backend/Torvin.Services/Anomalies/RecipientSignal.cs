namespace Torvin.Services.Anomalies;

// Primalac: prvi novac tom primaocu je 0,5, a 1 kad je i iznos iznad korisnikovog prosjeka. Poznat primalac je 0. Bez
// obrasca (hladni start) je svaki primalac nov, pa bi signal stalno uzbunjivao i tada je 0
public sealed class RecipientSignal : IAnomalySignal
{
    public decimal Score(AnomalyInput input)
    {
        var history = input.History;
        if (history.IsColdStart || history.ToRecipientCount > 0)
        {
            return 0m;
        }

        return input.Amount > history.Mean ? 1m : 0.5m;
    }
}
