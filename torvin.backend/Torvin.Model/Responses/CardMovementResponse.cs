using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Jedna promjena u historiji kartice: transakcija ili štednja, uvijek tačno jedno od to dvoje
public sealed record CardMovementResponse(TransactionResponse? Transaction, CardSavingsResponse? Savings);

// Uplata na cilj štednje ili povlačenje s njega. Obrisan cilj zadrži naziv, a ID nema, jer se više ne može otvoriti
public sealed record CardSavingsResponse(
    int? SavingsGoalId,
    string GoalName,
    SavingsMovementType Type,
    decimal Amount,
    string CurrencyCode,
    DateTime CreatedAt);
