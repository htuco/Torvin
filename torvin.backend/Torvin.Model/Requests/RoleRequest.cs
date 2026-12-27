using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Isti request za kreiranje i izmjenu, jer uloga ima samo naziv
public sealed class RoleRequest
{
    [Required(ErrorMessage = "Naziv je obavezan.")]
    [MaxLength(20, ErrorMessage = "Naziv može imati najviše 20 znakova.")]
    public string Name { get; set; } = "";
}
