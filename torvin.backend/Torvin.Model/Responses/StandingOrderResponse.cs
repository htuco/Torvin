using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Isti oblik za vlasnika i admin nadzor. Valuta je valuta izvorne kartice. NextExecutionAt (UTC) postoji samo dok je
// nalog aktivan: pauziran, otkazan, završen i neuspio nalog nema sljedeće izvršenje. CancellationReason ima nalog koji
// je otkazao administrator
public sealed record StandingOrderResponse(
    int Id,
    int UserId,
    string OwnerFirstName,
    string OwnerLastName,
    string? OwnerPhotoKey,
    int SourceCardId,
    string? SourceCardName,
    string SourceCardLast4,
    string CurrencyCode,
    bool IsSourceCardActive,
    int RecipientUserId,
    string RecipientFirstName,
    string RecipientLastName,
    string? RecipientPhotoKey,
    decimal Amount,
    string? Note,
    StandingOrderFrequency Frequency,
    DateOnly StartDate,
    DateOnly? EndDate,
    DateTime? NextExecutionAt,
    StandingOrderStatus Status,
    string? CancellationReason,
    DateTime CreatedAt) : IHasId;
