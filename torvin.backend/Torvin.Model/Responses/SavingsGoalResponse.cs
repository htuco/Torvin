namespace Torvin.Model.Responses;

// Napredak računa server: Percent je cijeli broj zaokružen nadolje i najviše 100, pa 99,99 % piše 99 dok cilj nije
// dostignut. DaysLeft je null bez roka, a negativan kad je rok prošao. Dostignut cilj ima AchievedAt (prvi put)
public sealed record SavingsGoalResponse(
    int Id,
    string Name,
    decimal TargetAmount,
    decimal CurrentAmount,
    decimal RemainingAmount,
    int Percent,
    int CurrencyId,
    string CurrencyCode,
    DateOnly? Deadline,
    int? DaysLeft,
    DateTime? AchievedAt,
    DateTime CreatedAt) : IHasId;
