using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Admin dodaje novac na aktivnu karticu. Razlog je napomena transakcije, pa ga vidi i vlasnik kartice
public sealed class CardTopUpRequest
{
    public const int ReasonMinLength = 5;
    public const int ReasonMaxLength = 200;
    public const string ReasonLengthMessage = "Razlog mora imati 5–200 znakova.";

    [MoneyAmount]
    public decimal Amount { get; set; }

    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
