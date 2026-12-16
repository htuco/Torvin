namespace Torvin.Services.Anomalies;

// Skor i doprinos svakog signala (težina × signal / zbir težina). Zbir doprinosa je skor, pa se vidi zašto je transakcija
// označena
public sealed record AnomalyResult(
    decimal Score,
    decimal AmountContribution,
    decimal FrequencyContribution,
    decimal TimeContribution,
    decimal RecipientContribution,
    bool IsAnomaly);
