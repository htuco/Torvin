using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Jedan pokušaj izvršenja: termin, redni broj pokušaja tog termina i ishod. Uspjeh pokazuje na transakciju, a neuspjeh
// ima razlog
public sealed record StandingOrderExecutionResponse(
    int Id,
    DateTime ScheduledFor,
    int AttemptNumber,
    StandingOrderExecutionStatus Status,
    string? FailureReason,
    int? TransactionId,
    DateTime CreatedAt) : IHasId;
