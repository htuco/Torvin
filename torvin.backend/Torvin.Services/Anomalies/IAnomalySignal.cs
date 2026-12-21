namespace Torvin.Services.Anomalies;

// Jedan signal anomalije. Vraća broj od 0 (uobičajeno) do 1 (potpuno neuobičajeno)
public interface IAnomalySignal
{
    decimal Score(AnomalyInput input);
}
