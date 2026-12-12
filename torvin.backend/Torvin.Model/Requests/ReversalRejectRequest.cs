using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Admin odbija zahtjev za poništenje uvijek uz obrazloženje. Podnosilac ga dobija u notifikaciji i emailu
public sealed class ReversalRejectRequest
{
    public const int ReasonMinLength = 5;
    public const int ReasonMaxLength = 500;
    public const string ReasonLengthMessage = "Obrazloženje mora imati 5–500 znakova.";

    [Required(ErrorMessage = "Obrazloženje je obavezno.")]
    [StringLength(ReasonMaxLength, MinimumLength = ReasonMinLength, ErrorMessage = ReasonLengthMessage)]
    public string? Reason { get; set; }
}
