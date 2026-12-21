using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Admin blokira korisnika uvijek uz razlog. Razlog ostaje u audit tragu i ide korisniku u emailu
public sealed class UserBlockRequest
{
    public const int ReasonMinLength = 5;
    public const int ReasonMaxLength = 200;
    public const string ReasonLengthMessage = "Razlog mora imati 5–200 znakova.";

    // Bez podrazumijevane prazne vrijednosti, da izostavljen razlog dobije samo poruku "obavezan", a ne i poruku o dužini
    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
