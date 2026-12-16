using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Limit za jednu kategoriju u jednom mjesecu i valuti. Vlasnik je prijavljeni korisnik
public sealed class BudgetInsertRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Kategorija je obavezna.")]
    public int TransactionCategoryId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Valuta je obavezna.")]
    public int CurrencyId { get; set; }

    [Range(2000, 2100, ErrorMessage = "Godina mora biti između 2000 i 2100.")]
    public int Year { get; set; }

    [Range(1, 12, ErrorMessage = "Mjesec mora biti između 1 i 12.")]
    public int Month { get; set; }

    [MoneyAmount]
    public decimal LimitAmount { get; set; }
}
