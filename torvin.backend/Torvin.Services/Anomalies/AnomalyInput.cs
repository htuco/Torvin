namespace Torvin.Services.Anomalies;

// Transakcija koja se ocjenjuje i obrazac korisnika prije nje
public sealed record AnomalyInput(decimal Amount, AnomalyHistory History);
