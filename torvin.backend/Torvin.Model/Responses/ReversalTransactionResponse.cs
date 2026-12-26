namespace Torvin.Model.Responses;

// Originalna transakcija u admin detalju poništenja: obje strane, jer admin nije učesnik i gleda je spolja
public sealed record ReversalTransactionResponse(
    int Id,
    string ReferenceNumber,
    decimal Amount,
    string CurrencyCode,
    string TransactionTypeCode,
    string TransactionTypeName,
    string TransactionStatusCode,
    string TransactionStatusName,
    string? Note,
    int SenderUserId,
    string SenderFirstName,
    string SenderLastName,
    string? SenderPhotoKey,
    string? SenderCardLast4,
    int ReceiverUserId,
    string ReceiverFirstName,
    string ReceiverLastName,
    string? ReceiverPhotoKey,
    string? ReceiverCardLast4,
    DateTime CreatedAt);
