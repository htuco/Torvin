using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Red liste zahtjeva za poništenje, isti za korisnika i admina. Iznos i valuta su iz originalne transakcije, a
// CorrectiveTransactionId pokazuje na transakciju kojom je novac vraćen
public sealed record ReversalRequestResponse(
    int Id,
    int TransactionId,
    string TransactionReferenceNumber,
    decimal Amount,
    string CurrencyCode,
    int RequestedByUserId,
    string RequestedByFirstName,
    string RequestedByLastName,
    string? RequestedByPhotoKey,
    string Reason,
    ReversalRequestStatus Status,
    string? DecisionReason,
    DateTime CreatedAt,
    DateTime? DecidedAt,
    int? CorrectiveTransactionId) : IHasId;
