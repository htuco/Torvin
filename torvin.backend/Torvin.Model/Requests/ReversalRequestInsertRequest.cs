using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Pošiljalac objašnjava zašto traži povrat. Transakcija je u ruti, a admin razlog vidi u detaljima zahtjeva
public sealed class ReversalRequestInsertRequest
{
    public const int ReasonMinLength = 10;
    public const int ReasonMaxLength = 500;
    public const string ReasonLengthMessage = "Razlog mora imati 10–500 znakova.";

    // Bez podrazumijevane prazne vrijednosti, da izostavljen razlog dobije samo poruku "obavezan", a ne i poruku o dužini
    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
