using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Zbir mojih budžeta jednog mjeseca u jednoj valuti (kartica "Budžet" na Početnoj). Percent i State se računaju iz
// zbira, istim pravilom kao za jedan budžet
public sealed record DashboardBudgetResponse(
    string CurrencyCode,
    int Year,
    int Month,
    decimal LimitAmount,
    decimal SpentAmount,
    int Percent,
    BudgetState State);
