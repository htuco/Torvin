using Microsoft.EntityFrameworkCore;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface IDashboardService
{
    Task<DashboardResponse> GetMineAsync(CancellationToken cancellationToken = default);
}

// Početna mobilne jednim pozivom. Upiti idu jedan za drugim, jer jedan DbContext ne radi paralelno. Kartice i
// transakcije daju njihovi servisi, da oznaka admin blokade i pogled iz mog ugla ostanu na jednom mjestu
public sealed class DashboardService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    ICardService cardService,
    ITransactionService transactionService,
    ISavingsGoalService savingsGoalService) : IDashboardService
{
    public const int RecentTransactionCount = 5;

    public async Task<DashboardResponse> GetMineAsync(CancellationToken cancellationToken = default)
    {
        var balances = await BalancesAsync(cancellationToken);
        var cards = await cardService.GetMineOpenAsync(cancellationToken);
        var transactions = await transactionService.GetMineAsync(
            new TransactionSearchObject { PageSize = RecentTransactionCount }, cancellationToken);
        var topSavingsGoal = await savingsGoalService.GetMineClosestAsync(cancellationToken);
        return new DashboardResponse(balances, cards, transactions.Items, topSavingsGoal);
    }

    // Zbir svih mojih kartica po valuti, i prijavljenih, jer novac na njima ostaje moj (zatvorena ima 0).
    // Valuta podrazumijevane kartice je prva, jer na nju stiže novac
    private async Task<IReadOnlyList<CurrencyBalanceResponse>> BalancesAsync(CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        return await context.Cards.AsNoTracking()
            .Where(c => c.UserId == userId)
            .GroupBy(c => c.Currency.Code)
            .OrderByDescending(g => g.Max(c => c.IsDefault ? 1 : 0))
            .ThenBy(g => g.Key)
            .Select(g => new CurrencyBalanceResponse(g.Key, g.Sum(c => c.Balance)))
            .ToListAsync(cancellationToken);
    }
}
