using System.ComponentModel.DataAnnotations;
using Torvin.Model.Enums;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Primalac se ne mijenja: drugi primalac je novi nalog. Kartica se mijenja, npr. kad je stara blokirana ili prijavljena
// kao izgubljena, pa je nalog pauziran. Datum početka se mijenja samo dok nalog nije nijednom izvršavan
public sealed class StandingOrderUpdateRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Kartica je obavezna.")]
    public int SourceCardId { get; set; }

    [MoneyAmount]
    public decimal Amount { get; set; }

    [EnumDataType(typeof(StandingOrderFrequency), ErrorMessage = StandingOrderInsertRequest.FrequencyMessage)]
    public StandingOrderFrequency Frequency { get; set; }

    public DateOnly StartDate { get; set; }

    public DateOnly? EndDate { get; set; }

    [MaxLength(200, ErrorMessage = "Napomena može imati najviše 200 znakova.")]
    public string? Note { get; set; }
}
