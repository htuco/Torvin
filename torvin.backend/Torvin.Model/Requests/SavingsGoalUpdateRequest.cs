using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Valuta se ne mijenja, jer cilj već može imati novac u njoj
public sealed class SavingsGoalUpdateRequest
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [MaxLength(100, ErrorMessage = "Naziv može imati najviše 100 znakova.")]
    public string Name { get; set; } = "";

    [MoneyAmount]
    public decimal TargetAmount { get; set; }

    public DateOnly? Deadline { get; set; }
}
