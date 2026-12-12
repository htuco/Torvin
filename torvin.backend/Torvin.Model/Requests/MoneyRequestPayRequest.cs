using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Platilac bira svoju karticu. Iznos i valuta su iz zahtjeva, a karticu podnosioca bira server
public sealed class MoneyRequestPayRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Kartica je obavezna.")]
    public int FromCardId { get; set; }
}
