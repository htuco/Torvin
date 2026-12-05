using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Odbijanje zahtjeva za novac uvijek ima razlog. Podnosilac ga vidi u notifikaciji i u detaljima zahtjeva
public sealed class MoneyRequestRejectRequest
{
    public const int ReasonMinLength = 5;
    public const int ReasonMaxLength = 200;
    public const string ReasonLengthMessage = "Razlog mora imati 5–200 znakova.";

    // Bez podrazumijevane prazne vrijednosti, da izostavljen razlog dobije samo poruku "obavezan", a ne i poruku o dužini
    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
