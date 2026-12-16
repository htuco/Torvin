using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Vlasnik je prijavljeni korisnik. Valuta se bira jednom: uplate i povlačenja idu samo s kartica te valute
public sealed class SavingsGoalInsertRequest
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [MaxLength(100, ErrorMessage = "Naziv može imati najviše 100 znakova.")]
    public string Name { get; set; } = "";

    [MoneyAmount]
    public decimal TargetAmount { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Valuta je obavezna.")]
    public int CurrencyId { get; set; }

    public DateOnly? Deadline { get; set; }
}
