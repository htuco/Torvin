using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Admin dashboard jednim pozivom. Promet i grafikon su u osnovnoj valuti (TurnoverCurrencyCode), jer kursa nema, a
// promet ostalih valuta je napomena. Uz brojke ide i vrijednost prethodnog perioda, a promjenu u procentima računa prikaz
public sealed record AdminDashboardResponse(
    AdminDashboardRange Range,
    DateOnly PeriodFrom,
    DateOnly PeriodTo,
    int UserCount,
    int NewUsersThisMonth,
    int ActiveCardCount,
    int BlockedCardCount,
    int TransactionsToday,
    int TransactionsYesterday,
    int TransactionCount,
    DateTime? FirstTransactionAt,
    string TurnoverCurrencyCode,
    decimal Turnover,
    decimal PreviousTurnover,
    IReadOnlyList<CurrencyBalanceResponse> OtherCurrencyTurnover,
    IReadOnlyList<AdminDailyVolumeResponse> Volume,
    IReadOnlyList<AdminTransactionResponse> RecentTransactions,
    int PendingReversalCount,
    int UnverifiedUserCount,
    int ReportedCardCount);
