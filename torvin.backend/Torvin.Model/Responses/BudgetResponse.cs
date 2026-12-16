using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Budžet mjeseca s potrošnjom koju računa server. Percent je cijeli broj zaokružen nadolje i može preći 100
public sealed record BudgetResponse(
    int Id,
    int TransactionCategoryId,
    string TransactionCategoryName,
    int CurrencyId,
    string CurrencyCode,
    int Year,
    int Month,
    decimal LimitAmount,
    decimal SpentAmount,
    decimal RemainingAmount,
    int Percent,
    BudgetState State) : IHasId;
