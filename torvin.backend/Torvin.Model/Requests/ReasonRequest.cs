using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Obavezan razlog odluke o tuđem zapisu: odbijanje i otkazivanje zahtjeva za novac, otkazivanje naloga, blokada
// korisnika i deaktivacija administratora. Vidi ga onaj koga se tiče, a ostaje i u audit tragu
public sealed class ReasonRequest
{
    public const int ReasonMinLength = 5;
    public const int ReasonMaxLength = 200;
    public const string ReasonLengthMessage = "Razlog mora imati 5–200 znakova.";

    // Bez podrazumijevane prazne vrijednosti, da izostavljen razlog dobije samo poruku "obavezan", a ne i poruku o dužini
    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
