using System.ComponentModel.DataAnnotations;
using Torvin.Model.Enums;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Vlasnik je prijavljeni korisnik. Valuta se ne šalje: nalog plaća u valuti izvorne kartice, kao prenos. Karticu
// primaoca bira server u trenutku izvršenja, pa klijent nikad ne šalje ID tuđe kartice. Jednokratni nalog nema kraj
public sealed class StandingOrderInsertRequest
{
    public const string FrequencyMessage = "Učestalost mora biti Once, Daily, Weekly ili Monthly.";

    [Range(1, int.MaxValue, ErrorMessage = "Kartica je obavezna.")]
    public int SourceCardId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Primalac je obavezan.")]
    public int RecipientUserId { get; set; }

    [MoneyAmount]
    public decimal Amount { get; set; }

    [EnumDataType(typeof(StandingOrderFrequency), ErrorMessage = FrequencyMessage)]
    public StandingOrderFrequency Frequency { get; set; }

    public DateOnly StartDate { get; set; }

    public DateOnly? EndDate { get; set; }

    [MaxLength(200, ErrorMessage = "Napomena može imati najviše 200 znakova.")]
    public string? Note { get; set; }
}
