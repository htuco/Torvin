using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Services;

public interface IAdminDashboardService
{
    Task<AdminDashboardResponse> GetAsync(AdminDashboardRange range, CancellationToken cancellationToken = default);
}

// Admin dashboard jednim pozivom (prijava §4.1, mockup 1). Svaka brojka je jedan agregacijski upit u bazi, a upiti idu
// jedan za drugim, jer jedan DbContext ne radi paralelno. Dani su lokalni (Europe/Sarajevo), a vremena u bazi UTC.
// Kursa nema, pa su promet i grafikon u BAM, a promet ostalih valuta ide kao napomena
public sealed class AdminDashboardService(TorvinDbContext context, ITransactionService transactionService)
    : IAdminDashboardService
{
    public const int RecentTransactionCount = 5;
    public const string TurnoverCurrencyCode = CurrencyCodes.BAM;

    public async Task<AdminDashboardResponse> GetAsync(AdminDashboardRange range,
        CancellationToken cancellationToken = default)
    {
        var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
        var days = range switch
        {
            AdminDashboardRange.Today => 1,
            AdminDashboardRange.Last7Days => 7,
            _ => 30,
        };
        var periodFrom = today.AddDays(1 - days);

        var todayStart = BudgetMath.StartOfDayUtc(today);
        var yesterdayStart = BudgetMath.StartOfDayUtc(today.AddDays(-1));
        var periodEnd = BudgetMath.StartOfDayUtc(today.AddDays(1));
        var periodStart = BudgetMath.StartOfDayUtc(periodFrom);
        var previousStart = BudgetMath.StartOfDayUtc(periodFrom.AddDays(-days));
        var monthStart = BudgetMath.StartOfDayUtc(new DateOnly(today.Year, today.Month, 1));

        var users = await context.Users.AsNoTracking()
            .Where(u => u.Role.Name == AppRoles.User)
            .GroupBy(_ => 1)
            .Select(g => new
            {
                Total = g.Count(),
                New = g.Count(u => u.CreatedAt >= monthStart),
                Unverified = g.Count(u => u.IsActive && !u.EmailConfirmed),
            })
            .FirstOrDefaultAsync(cancellationToken);

        var cards = await context.Cards.AsNoTracking()
            .GroupBy(c => c.CardStatus.Code)
            .Select(g => new { Code = g.Key, Count = g.Count() })
            .ToDictionaryAsync(g => g.Code, g => g.Count, cancellationToken);

        var transactions = await context.Transactions.AsNoTracking()
            .GroupBy(_ => 1)
            .Select(g => new
            {
                Total = g.Count(),
                Today = g.Count(t => t.CreatedAt >= todayStart && t.CreatedAt < periodEnd),
                Yesterday = g.Count(t => t.CreatedAt >= yesterdayStart && t.CreatedAt < todayStart),
                First = g.Min(t => (DateTime?)t.CreatedAt),
            })
            .FirstOrDefaultAsync(cancellationToken);

        // Promet su uspješne transakcije. Poništena (Reversed) više nije promet, kao ni kod budžeta
        var turnover = await Turnover()
            .Where(t => t.CreatedAt >= previousStart && t.CreatedAt < periodEnd)
            .GroupBy(t => t.Currency.Code)
            .OrderBy(g => g.Key)
            .Select(g => new
            {
                Code = g.Key,
                Current = g.Sum(t => t.CreatedAt >= periodStart ? t.Amount : 0),
                Previous = g.Sum(t => t.CreatedAt < periodStart ? t.Amount : 0),
            })
            .ToListAsync(cancellationToken);
        var baseTurnover = turnover.FirstOrDefault(t => t.Code == TurnoverCurrencyCode);

        var pendingReversals = await context.ReversalRequests.AsNoTracking()
            .CountAsync(r => r.Status == ReversalRequestStatus.Pending, cancellationToken);
        var recent = await transactionService.GetAllAsync(
            new AdminTransactionSearchObject { PageSize = RecentTransactionCount }, cancellationToken);

        return new AdminDashboardResponse(
            range,
            periodFrom,
            today,
            users?.Total ?? 0,
            users?.New ?? 0,
            cards.GetValueOrDefault(CardStatusCodes.Active),
            cards.GetValueOrDefault(CardStatusCodes.Blocked),
            transactions?.Today ?? 0,
            transactions?.Yesterday ?? 0,
            transactions?.Total ?? 0,
            transactions?.First,
            TurnoverCurrencyCode,
            baseTurnover?.Current ?? 0,
            baseTurnover?.Previous ?? 0,
            [.. turnover.Where(t => t.Code != TurnoverCurrencyCode && t.Current != 0)
                .Select(t => new CurrencyBalanceResponse(t.Code, t.Current))],
            await VolumeAsync(periodFrom, today, periodStart, periodEnd, cancellationToken),
            recent.Items,
            pendingReversals,
            users?.Unverified ?? 0,
            cards.GetValueOrDefault(CardStatusCodes.Lost) + cards.GetValueOrDefault(CardStatusCodes.Stolen));
    }

    // Baza grupiše po UTC satu (najviše 24 grupe po danu), a sati se ovdje slažu u lokalne dane. Tako je dan tačan i
    // kad se mijenja ljetno vrijeme. Dani bez prometa dobijaju nulu, da grafikon nema rupa
    private async Task<IReadOnlyList<AdminDailyVolumeResponse>> VolumeAsync(DateOnly from, DateOnly to,
        DateTime periodStart, DateTime periodEnd, CancellationToken cancellationToken)
    {
        var hours = await Turnover()
            .Where(t => t.Currency.Code == TurnoverCurrencyCode && t.CreatedAt >= periodStart && t.CreatedAt < periodEnd)
            .GroupBy(t => new { t.CreatedAt.Year, t.CreatedAt.Month, t.CreatedAt.Day, t.CreatedAt.Hour })
            .Select(g => new { g.Key, Amount = g.Sum(t => t.Amount), Count = g.Count() })
            .ToListAsync(cancellationToken);

        var byDay = hours
            .GroupBy(h => NextRunCalculator.LocalDate(
                new DateTime(h.Key.Year, h.Key.Month, h.Key.Day, h.Key.Hour, 0, 0, DateTimeKind.Utc)))
            .ToDictionary(g => g.Key, g => (Amount: g.Sum(h => h.Amount), Count: g.Sum(h => h.Count)));

        var volume = new List<AdminDailyVolumeResponse>();
        for (var day = from; day <= to; day = day.AddDays(1))
        {
            var (amount, count) = byDay.GetValueOrDefault(day);
            volume.Add(new AdminDailyVolumeResponse(day, amount, count));
        }

        return volume;
    }

    // Promet je novac koji je prešao drugom korisniku. Dopuna je ulaz u sistem, prenos između svojih kartica može
    // ponavljati isti iznos, a korekcija samo vraća poništen prenos, pa bi sve tri dizale promet bez ijednog plaćanja
    private static readonly string[] NotTurnover =
        [TransactionTypeCodes.TopUp, TransactionTypeCodes.OwnCardTransfer, TransactionTypeCodes.Correction];

    private IQueryable<Transaction> Turnover() =>
        context.Transactions.AsNoTracking().Where(t => t.TransactionStatus.Code == TransactionStatusCodes.Completed
            && !NotTurnover.Contains(t.TransactionType.Code));
}
