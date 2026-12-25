using System.ComponentModel.DataAnnotations;
using Torvin.Model.Enums;

namespace Torvin.Model.Requests;

// Ishod pregleda označene transakcije. Napomena je obavezna samo za sumnjivu, a to i dužinu bez razmaka provjerava servis
public sealed class AnomalyReviewRequest
{
    public const int NoteMinLength = 5;
    public const int NoteMaxLength = 500;
    public const string NoteLengthMessage = "Napomena mora imati 5–500 znakova.";
    public const string NoteRequiredMessage = "Za sumnjivu transakciju napomena je obavezna.";
    public const string OutcomeRequired = "Izaberite ishod pregleda.";

    [Required(ErrorMessage = OutcomeRequired)]
    [EnumDataType(typeof(AnomalyReviewOutcome), ErrorMessage = OutcomeRequired)]
    public AnomalyReviewOutcome? Outcome { get; set; }

    [StringLength(NoteMaxLength, ErrorMessage = NoteLengthMessage)]
    public string? Note { get; set; }
}
