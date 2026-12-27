using System.ComponentModel.DataAnnotations;
using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

public sealed class ResendVerificationRequest
{
    [Required(ErrorMessage = "Email je obavezan.")]
    [MaxLength(256, ErrorMessage = "Email može imati najviše 256 znakova.")]
    [EmailFormat]
    public string Email { get; set; } = "";
}
