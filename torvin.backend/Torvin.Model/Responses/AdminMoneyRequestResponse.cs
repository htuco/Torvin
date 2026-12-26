using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Zahtjev za novac iz pogleda admina: podnosilac traži novac od platioca. TransactionId pokazuje na plaćanje
public sealed record AdminMoneyRequestResponse(
    int Id,
    int RequesterUserId,
    string RequesterFirstName,
    string RequesterLastName,
    string? RequesterPhotoKey,
    int PayerUserId,
    string PayerFirstName,
    string PayerLastName,
    string? PayerPhotoKey,
    decimal Amount,
    string CurrencyCode,
    string? Note,
    MoneyRequestStatus Status,
    string? RejectionReason,
    string? CancellationReason,
    DateTime CreatedAt,
    DateTime? RespondedAt,
    int? TransactionId) : IHasId;
