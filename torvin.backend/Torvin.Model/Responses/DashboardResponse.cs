namespace Torvin.Model.Responses;

// Početna mobilne jednim pozivom. Balans je po valuti (valuta podrazumijevane kartice prva), kartice su otvorene
// (podrazumijevana prva), a transakcije su zadnje, najnovije prve
public sealed record DashboardResponse(
    IReadOnlyList<CurrencyBalanceResponse> Balances,
    IReadOnlyList<CardResponse> Cards,
    IReadOnlyList<TransactionResponse> RecentTransactions);
