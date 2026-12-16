using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Uplata na cilj s moje kartice ili povlačenje s cilja na moju karticu, u valuti cilja
public sealed class SavingsMoveRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Kartica je obavezna.")]
    public int CardId { get; set; }

    [MoneyAmount]
    public decimal Amount { get; set; }
}
