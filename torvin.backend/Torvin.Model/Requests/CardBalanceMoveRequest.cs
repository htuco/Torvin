using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Iznos se ne šalje: prebacuje se cijeli balans kartice iz rute, a ciljna kartica mora biti moja
public sealed class CardBalanceMoveRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Kartica je obavezna.")]
    public int ToCardId { get; set; }
}
