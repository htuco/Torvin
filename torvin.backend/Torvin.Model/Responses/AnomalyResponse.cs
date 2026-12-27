using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Skor anomalije i doprinos svakog signala (zbir doprinosa je skor), uz osnovne podatke transakcije. TransactionCreatedAt
// je vrijeme transakcije, a CreatedAt vrijeme detekcije. SenderCardId vodi na karticu s koje je novac otišao, a Review* su
// prazni dok transakcija čeka pregled
public sealed record AnomalyResponse(
    int Id,
    int TransactionId,
    string ReferenceNumber,
    int SenderUserId,
    int? SenderCardId,
    string SenderFirstName,
    string SenderLastName,
    string? SenderPhotoKey,
    string ReceiverFirstName,
    string ReceiverLastName,
    string? ReceiverPhotoKey,
    decimal Amount,
    string CurrencyCode,
    DateTime TransactionCreatedAt,
    decimal Score,
    decimal AmountScore,
    decimal FrequencyScore,
    decimal TimeScore,
    decimal RecipientScore,
    bool IsAnomaly,
    DateTime CreatedAt,
    AnomalyReviewOutcome? ReviewOutcome,
    string? ReviewNote,
    DateTime? ReviewedAt,
    string? ReviewedByFirstName,
    string? ReviewedByLastName,
    string? ReviewedByPhotoKey,
    bool IsReviewerSystemAdmin) : IHasId;
