using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Zahtjev za novac iz pogleda prijavljenog korisnika: Sent ako ga je on poslao, Received ako se novac traži od njega.
// Druga strana je onaj drugi učesnik, a TransactionId pokazuje na transakciju kojom je zahtjev plaćen
public sealed record MoneyRequestResponse(
    int Id,
    TransactionDirection Direction,
    int CounterpartyUserId,
    string CounterpartyFirstName,
    string CounterpartyLastName,
    string? CounterpartyPhotoKey,
    decimal Amount,
    int CurrencyId,
    string CurrencyCode,
    string? Note,
    MoneyRequestStatus Status,
    string? RejectionReason,
    string? CancellationReason,
    DateTime CreatedAt,
    DateTime? RespondedAt,
    int? TransactionId) : IHasId;
