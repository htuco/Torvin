using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Prenos na moju drugu karticu. S aktivne kartice iz rute ide zadati iznos, a s izgubljene ili ukradene cijeli balans, pa
// se za nju iznos ne šalje
public sealed class CardBalanceMoveRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Kartica je obavezna.")]
    public int ToCardId { get; set; }

    [MoneyAmount]
    public decimal? Amount { get; set; }
}
