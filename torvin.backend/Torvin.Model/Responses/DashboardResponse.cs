namespace Torvin.Model.Responses;

// Početna mobilne jednim pozivom. Balans je po valuti (valuta podrazumijevane kartice prva), kartice su otvorene
// (podrazumijevana prva), a transakcije su zadnje, najnovije prve. TopSavingsGoal je aktivan cilj najbliži iznosu
// (kartica "Štednja"), a null kad aktivnog cilja nema
public sealed record DashboardResponse(
    IReadOnlyList<CurrencyBalanceResponse> Balances,
    IReadOnlyList<CardResponse> Cards,
    IReadOnlyList<TransactionResponse> RecentTransactions,
    SavingsGoalResponse? TopSavingsGoal);
