using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

public sealed class PasswordChangeRequest
{
    [Required(ErrorMessage = "Trenutna lozinka je obavezna.")]
    public string CurrentPassword { get; set; } = "";

    [Required(ErrorMessage = "Nova lozinka je obavezna.")]
    [StrongPassword]
    public string NewPassword { get; set; } = "";

    [Required(ErrorMessage = "Potvrda lozinke je obavezna.")]
    [Compare(nameof(NewPassword), ErrorMessage = "Lozinke se ne poklapaju.")]
    public string ConfirmPassword { get; set; } = "";
}
