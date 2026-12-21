using System.Globalization;
using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Model.Validation;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface IBudgetService
{
    Task<PagedResult<BudgetResponse>> GetMineAsync(BudgetSearchObject search, CancellationToken cancellationToken = default);

    Task<BudgetResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<DashboardBudgetResponse?> GetMineMonthTotalAsync(string currencyCode, int year, int month,
        CancellationToken cancellationToken = default);

    Task<BudgetResponse> CreateAsync(BudgetInsertRequest request, CancellationToken cancellationToken = default);

    Task<BudgetResponse> UpdateAsync(int id, BudgetUpdateRequest request, CancellationToken cancellationToken = default);

    Task DeleteAsync(int id, CancellationToken cancellationToken = default);
}

// Mjesečni budžeti prijavljenog korisnika: limit po kategoriji, mjesecu i valuti, i potrošnja u odnosu na limit. Potrošnju
// računa BudgetMath iz transakcija, jednim GroupBy upitom za cijelu stranicu. Upozorenja šalje Worker
public sealed class BudgetService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    ILogger<BudgetService> logger) : IBudgetService
{
    public const string NotFound = "Budžet nije pronađen.";
    public const string CategoryMissing = "Odabrana kategorija ne postoji.";
    public const string CurrencyMissing = "Odabrana valuta ne postoji.";
    public const string MonthFormat = BudgetSearchObject.MonthFormat;
    public const string Duplicate = "Budžet za tu kategoriju u tom mjesecu već postoji.";
    public const string Conflict = "Budžet je u međuvremenu promijenjen. Osvježite podatke i pokušajte ponovo.";

    public async Task<PagedResult<BudgetResponse>> GetMineAsync(BudgetSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var (year, month) = MonthOf(search.Month);
        var query = Mine(userId).Where(b => b.Year == year && b.Month == month);
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(b => b.TransactionCategory.Name.Contains(fts));
        }

        // Najnoviji budžet je prvi, pa se novi vidi na vrhu liste odmah poslije snimanja
        var page = await query.OrderByDescending(b => b.CreatedAt).ThenByDescending(b => b.Id)
            .Select(Row)
            .ToPagedResultAsync(search, cancellationToken);
        var spent = await SpentAsync(userId, year, month, page.Items, cancellationToken);
        return new PagedResult<BudgetResponse>([.. page.Items.Select(row => ToResponse(row, spent))], page.TotalCount,
            page.Page, page.PageSize);
    }

    public async Task<BudgetResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var row = await Mine(userId).Where(b => b.Id == id).Select(Row).FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
        var spent = await SpentAsync(userId, row.Year, row.Month, [row], cancellationToken);
        return ToResponse(row, spent);
    }

    // Budžeta u mjesecu ima koliko i kategorija, pa se čitaju svi. Potrošnja je isti GroupBy kao za listu
    public async Task<DashboardBudgetResponse?> GetMineMonthTotalAsync(string currencyCode, int year, int month,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var rows = await Mine(userId)
            .Where(b => b.Year == year && b.Month == month && b.Currency.Code == currencyCode)
            .Select(Row)
            .ToListAsync(cancellationToken);
        if (rows.Count == 0)
        {
            return null;
        }

        var spent = await SpentAsync(userId, year, month, rows, cancellationToken);
        var budgets = rows.Select(row => ToResponse(row, spent)).ToList();
        var limit = budgets.Sum(b => b.LimitAmount);
        var total = budgets.Sum(b => b.SpentAmount);
        return new DashboardBudgetResponse(currencyCode, year, month, limit, total, BudgetMath.Percent(total, limit),
            BudgetMath.StateOf(total, limit));
    }

    public async Task<BudgetResponse> CreateAsync(BudgetInsertRequest request, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi bez validacije modela
        EnsureValidLimit(request.LimitAmount);
        if (request.Year is < BudgetInsertRequest.MinYear or > BudgetInsertRequest.MaxYear)
        {
            throw ValidationException.ForField("year", BudgetInsertRequest.YearMessage);
        }

        if (request.Month is < 1 or > 12)
        {
            throw ValidationException.ForField("month", BudgetInsertRequest.MonthMessage);
        }

        await context.EnsureUserActiveAsync(userId, cancellationToken);
        if (!await context.TransactionCategories.AnyAsync(c => c.Id == request.TransactionCategoryId, cancellationToken))
        {
            throw ValidationException.ForField("transactionCategoryId", CategoryMissing);
        }

        if (!await context.Currencies.AnyAsync(c => c.Id == request.CurrencyId, cancellationToken))
        {
            throw ValidationException.ForField("currencyId", CurrencyMissing);
        }

        if (await Mine(userId).AnyAsync(b => b.TransactionCategoryId == request.TransactionCategoryId
                && b.Year == request.Year && b.Month == request.Month, cancellationToken))
        {
            throw ValidationException.ForField("transactionCategoryId", Duplicate);
        }

        var budget = new Budget
        {
            UserId = userId,
            TransactionCategoryId = request.TransactionCategoryId,
            CurrencyId = request.CurrencyId,
            Year = request.Year,
            Month = request.Month,
            LimitAmount = request.LimitAmount,
        };
        context.Budgets.Add(budget);

        // Dva istovremena kreiranja istog budžeta: drugo odbije unique indeks, s istom porukom. Druga greška baze ide dalje
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            if (await Mine(userId).AnyAsync(b => b.TransactionCategoryId == request.TransactionCategoryId
                    && b.Year == request.Year && b.Month == request.Month, cancellationToken))
            {
                throw ValidationException.ForField("transactionCategoryId", Duplicate);
            }

            throw;
        }

        logger.LogInformation("Budžet {BudgetId} za {Year}-{Month} napravio korisnik {UserId}.", budget.Id, budget.Year,
            budget.Month, userId);
        return await GetMineByIdAsync(budget.Id, cancellationToken);
    }

    // Nov limit briše zapamćeno upozorenje, pa Worker upozorava ponovo kad potrošnja dođe do novog praga
    public async Task<BudgetResponse> UpdateAsync(int id, BudgetUpdateRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        EnsureValidLimit(request.LimitAmount);
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var budget = await LoadOwnAsync(id, userId, cancellationToken);
        if (budget.LimitAmount != request.LimitAmount)
        {
            budget.LimitAmount = request.LimitAmount;
            budget.WarnedState = null;
            await SaveAsync(cancellationToken);
            logger.LogInformation("Budžet {BudgetId}: nov limit, promijenio korisnik {UserId}.", budget.Id, userId);
        }

        return await GetMineByIdAsync(budget.Id, cancellationToken);
    }

    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var budget = await LoadOwnAsync(id, userId, cancellationToken);
        context.Budgets.Remove(budget);
        await SaveAsync(cancellationToken);
        logger.LogInformation("Budžet {BudgetId} obrisao korisnik {UserId}.", budget.Id, userId);
    }

    // Potrošnja za kategorije sa stranice jednim GroupBy nad bazom, po kategoriji i valuti
    private async Task<Dictionary<(int CategoryId, int CurrencyId), decimal>> SpentAsync(int userId, int year, int month,
        IReadOnlyCollection<BudgetRow> rows, CancellationToken cancellationToken)
    {
        if (rows.Count == 0)
        {
            return [];
        }

        var categoryIds = rows.Select(r => r.TransactionCategoryId).Distinct().ToList();
        var (from, to) = BudgetMath.MonthRangeUtc(year, month);
        var sums = await BudgetMath.Spending(context, userId, from, to)
            .Where(t => categoryIds.Contains(t.TransactionCategoryId!.Value))
            .GroupBy(t => new { CategoryId = t.TransactionCategoryId!.Value, t.CurrencyId })
            .Select(g => new { g.Key.CategoryId, g.Key.CurrencyId, Spent = g.Sum(t => t.Amount) })
            .ToListAsync(cancellationToken);
        return sums.ToDictionary(s => (s.CategoryId, s.CurrencyId), s => s.Spent);
    }

    private static BudgetResponse ToResponse(BudgetRow row, Dictionary<(int CategoryId, int CurrencyId), decimal> spent)
    {
        var amount = spent.GetValueOrDefault((row.TransactionCategoryId, row.CurrencyId));
        return new BudgetResponse(row.Id, row.TransactionCategoryId, row.TransactionCategoryName, row.CurrencyId,
            row.CurrencyCode, row.Year, row.Month, row.LimitAmount, amount, Math.Max(0, row.LimitAmount - amount),
            BudgetMath.Percent(amount, row.LimitAmount), BudgetMath.StateOf(amount, row.LimitAmount));
    }

    // Bez mjeseca u pretrazi je tekući mjesec korisnika. Format provjerava i search, ali servis mogu zvati i testovi
    private static (int Year, int Month) MonthOf(string? month)
    {
        if (string.IsNullOrWhiteSpace(month))
        {
            return BudgetMath.MonthOf(DateTime.UtcNow);
        }

        if (!DateOnly.TryParseExact(month, "yyyy-MM", CultureInfo.InvariantCulture, DateTimeStyles.None, out var date))
        {
            throw ValidationException.ForField("month", MonthFormat);
        }

        return (date.Year, date.Month);
    }

    private IQueryable<Budget> Mine(int userId) => context.Budgets.AsNoTracking().Where(b => b.UserId == userId);

    // Tuđi budžet daje isti odgovor kao nepostojeći
    private async Task<Budget> LoadOwnAsync(int id, int userId, CancellationToken cancellationToken) =>
        await context.Budgets.FirstOrDefaultAsync(b => b.Id == id && b.UserId == userId, cancellationToken)
        ?? throw new NotFoundException(NotFound);

    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(Conflict);
        }
    }

    private static void EnsureValidLimit(decimal limit)
    {
        if (!Money.IsValidAmount(limit))
        {
            throw ValidationException.ForField("limitAmount", Money.InvalidAmount);
        }
    }

    private static readonly Expression<Func<Budget, BudgetRow>> Row = b => new BudgetRow(b.Id,
        b.TransactionCategoryId, b.TransactionCategory.Name, b.CurrencyId, b.Currency.Code, b.Year, b.Month, b.LimitAmount);

    private sealed record BudgetRow(int Id, int TransactionCategoryId, string TransactionCategoryName, int CurrencyId,
        string CurrencyCode, int Year, int Month, decimal LimitAmount);
}
