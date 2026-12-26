namespace Torvin.Model.Responses;

// Admin detalj korisnika (master-details): profil, balans po valuti (kursa nema), kartice i zadnje transakcije
public sealed record UserDetailResponse(
    UserResponse User,
    IReadOnlyList<CurrencyBalanceResponse> Balances,
    IReadOnlyList<CardResponse> Cards,
    IReadOnlyList<AdminTransactionResponse> RecentTransactions,
    // Tada ga običan administrator ne može aktivirati
    bool IsBlockedBySystemAdmin);
