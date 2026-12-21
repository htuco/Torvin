using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Isti request za kreiranje i izmjenu. Dolazi kao multipart forma zajedno sa slikom. Prazan datum znači objavu odmah
public sealed class NewsRequest
{
    [Required(ErrorMessage = "Naslov je obavezan.")]
    [MaxLength(150, ErrorMessage = "Naslov može imati najviše 150 znakova.")]
    public string Title { get; set; } = "";

    [Required(ErrorMessage = "Tekst je obavezan.")]
    [MaxLength(4000, ErrorMessage = "Tekst može imati najviše 4000 znakova.")]
    public string Content { get; set; } = "";

    public DateTime? PublishedAt { get; set; }
}
