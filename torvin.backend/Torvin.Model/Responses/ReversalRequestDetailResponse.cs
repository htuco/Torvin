namespace Torvin.Model.Responses;

// Admin detalj (master-details): zahtjev, originalna transakcija, ko je odlučio i korektivna transakcija ako je odobren
public sealed record ReversalRequestDetailResponse(
    ReversalRequestResponse Request,
    ReversalTransactionResponse OriginalTransaction,
    string? CorrectiveTransactionReferenceNumber,
    string? DecidedByFirstName,
    string? DecidedByLastName,
    string? DecidedByPhotoKey,
    bool IsDeciderSystemAdmin);
