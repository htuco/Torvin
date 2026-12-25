using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Admin otkazuje tuđi zahtjev za novac ili trajni nalog. Razlog vide korisnici kojih se tiče, a ostaje i u audit tragu
public sealed class AdminCancelRequest
{
    public const int ReasonMinLength = 5;
    public const int ReasonMaxLength = 200;
    public const string ReasonLengthMessage = "Razlog mora imati 5–200 znakova.";

    [Required(ErrorMessage = "Razlog je obavezan.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
