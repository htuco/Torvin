using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Podnosilac je prijavljeni korisnik, a platilac je korisnik iz pretrage. Valutu bira podnosilac, a plaća se s
// kartice iste valute
public sealed class MoneyRequestInsertRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Korisnik od koga tražite novac je obavezan.")]
    public int PayerUserId { get; set; }

    [MoneyAmount]
    public decimal Amount { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Valuta je obavezna.")]
    public int CurrencyId { get; set; }

    [MaxLength(200, ErrorMessage = "Poruka može imati najviše 200 znakova.")]
    public string? Note { get; set; }
}
