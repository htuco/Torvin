using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Budgets;

// Pravila budžeta na jednom mjestu, za API (pregled mjeseca) i Worker (upozorenja). Potrošnja se ne čuva nego se uvijek
// računa iz transakcija, pa nikad ne kasni za stvarnim stanjem
public static class BudgetMath
{
    // Od ovog procenta limita budžet je "blizu" i vlasnik dobija prvo upozorenje
    public const int NearPercent = 80;

    // Trošak je novac koji je otišao drugom korisniku. Prenos između mojih kartica i korekcija poništenja to nisu
    public static readonly IReadOnlyList<string> SpendingTypes =
        [TransactionTypeCodes.Transfer, TransactionTypeCodes.MoneyRequest, TransactionTypeCodes.StandingOrder];

    // Mjesec je kalendarski mjesec korisnika (Europe/Sarajevo), a transakcije se čuvaju u UTC-u
    public static (DateTime FromUtc, DateTime ToUtc) MonthRangeUtc(int year, int month)
    {
        var first = new DateOnly(year, month, 1);
        return (StartOfDayUtc(first), StartOfDayUtc(first.AddMonths(1)));
    }

    public static (int Year, int Month) MonthOf(DateTime utc)
    {
        var date = NextRunCalculator.LocalDate(utc);
        return (date.Year, date.Month);
    }

    // Moji uspješni troškovi u periodu, s kategorijom. Poništen prenos (Reversed) više nije trošak
    public static IQueryable<Transaction> Spending(TorvinDbContext context, int userId, DateTime fromUtc, DateTime toUtc) =>
        context.Transactions.AsNoTracking().Where(t => t.SenderUserId == userId
            && t.TransactionCategoryId != null
            && t.TransactionStatus.Code == TransactionStatusCodes.Completed
            && SpendingTypes.Contains(t.TransactionType.Code)
            && t.CreatedAt >= fromUtc && t.CreatedAt < toUtc);

    // Cijeli broj zaokružen nadolje, može preći 100
    public static int Percent(decimal spent, decimal limit) => (int)Math.Floor(spent * 100 / limit);

    public static BudgetState StateOf(decimal spent, decimal limit) =>
        spent > limit ? BudgetState.Over
        : spent * 100 >= limit * NearPercent ? BudgetState.Near
        : BudgetState.Ok;

    // Ponoć nije u rupi prelaza na ljetno vrijeme (02:00–03:00), pa je pretvaranje jednoznačno
    internal static DateTime StartOfDayUtc(DateOnly date) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified), NextRunCalculator.Zone);
}
