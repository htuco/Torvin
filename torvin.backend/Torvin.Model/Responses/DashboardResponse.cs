namespace Torvin.Model.Responses;

// Početna mobilne jednim pozivom. Balans je po valuti (valuta podrazumijevane kartice prva), kartice su otvorene
// (podrazumijevana prva), a transakcije su zadnje, najnovije prve. TopSavingsGoal je aktivan cilj najbliži iznosu
// (kartica "Štednja"), a null kad aktivnog cilja nema. MonthBudget je zbir budžeta tekućeg mjeseca u valuti prvog
// balansa (kartica "Budžet"), a null kad u toj valuti budžeta nema
public sealed record DashboardResponse(
    IReadOnlyList<CurrencyBalanceResponse> Balances,
    IReadOnlyList<CardResponse> Cards,
    IReadOnlyList<TransactionResponse> RecentTransactions,
    SavingsGoalResponse? TopSavingsGoal,
    DashboardBudgetResponse? MonthBudget);
