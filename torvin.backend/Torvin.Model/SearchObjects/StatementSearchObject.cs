using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.SearchObjects;

// Izvod jedne kartice za period. Dani su kalendarski (Europe/Sarajevo), a oba su uključena
public sealed class StatementSearchObject
{
    [Required(ErrorMessage = "Odaberite karticu.")]
    public int? CardId { get; set; }

    [Required(ErrorMessage = "Odaberite datum od.")]
    public DateOnly? From { get; set; }

    [Required(ErrorMessage = "Odaberite datum do.")]
    public DateOnly? To { get; set; }
}
