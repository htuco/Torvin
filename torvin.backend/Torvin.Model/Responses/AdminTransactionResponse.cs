namespace Torvin.Model.Responses;

// Transakcija iz pogleda admina: obje strane, jer admin nije učesnik. Od kartica se vide samo zadnje 4 cifre.
// AnomalyScore postoji samo kad je transakcija označena kao anomalija
public sealed record AdminTransactionResponse(
    int Id,
    string ReferenceNumber,
    decimal Amount,
    string CurrencyCode,
    string TransactionTypeCode,
    string TransactionTypeName,
    string TransactionStatusCode,
    string TransactionStatusName,
    string? TransactionCategoryName,
    string? Note,
    int SenderUserId,
    string SenderFirstName,
    string SenderLastName,
    string? SenderPhotoKey,
    int? SenderCardId,
    string? SenderCardLast4,
    int ReceiverUserId,
    string ReceiverFirstName,
    string ReceiverLastName,
    string? ReceiverPhotoKey,
    int? ReceiverCardId,
    string? ReceiverCardLast4,
    decimal? AnomalyScore,
    DateTime CreatedAt) : IHasId;
