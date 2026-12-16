using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Limit za jednu kategoriju u jednom mjesecu i valuti. Vlasnik je prijavljeni korisnik
public sealed class BudgetInsertRequest
{
    public const int MinYear = 2000;
    public const int MaxYear = 2100;
    public const string YearMessage = "Godina mora biti između 2000 i 2100.";
    public const string MonthMessage = "Mjesec mora biti između 1 i 12.";

    [Range(1, int.MaxValue, ErrorMessage = "Kategorija je obavezna.")]
    public int TransactionCategoryId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Valuta je obavezna.")]
    public int CurrencyId { get; set; }

    [Range(MinYear, MaxYear, ErrorMessage = YearMessage)]
    public int Year { get; set; }

    [Range(1, 12, ErrorMessage = MonthMessage)]
    public int Month { get; set; }

    [MoneyAmount]
    public decimal LimitAmount { get; set; }
}
