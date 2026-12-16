namespace Torvin.Model.Responses;

// Skor anomalije i doprinos svakog signala (zbir doprinosa je skor), uz osnovne podatke transakcije. TransactionCreatedAt
// je vrijeme transakcije, a CreatedAt vrijeme detekcije
public sealed record AnomalyResponse(
    int Id,
    int TransactionId,
    string ReferenceNumber,
    int SenderUserId,
    string SenderFirstName,
    string SenderLastName,
    string ReceiverFirstName,
    string ReceiverLastName,
    decimal Amount,
    string CurrencyCode,
    DateTime TransactionCreatedAt,
    decimal Score,
    decimal AmountScore,
    decimal FrequencyScore,
    decimal TimeScore,
    decimal RecipientScore,
    bool IsAnomaly,
    DateTime CreatedAt) : IHasId;
