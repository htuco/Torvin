using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Lozinke nema: privremenu pravi server
public sealed class AdministratorInsertRequest
{
    [Required(ErrorMessage = "Ime je obavezno.")]
    [MaxLength(50, ErrorMessage = "Ime može imati najviše 50 znakova.")]
    public string FirstName { get; set; } = "";

    [Required(ErrorMessage = "Prezime je obavezno.")]
    [MaxLength(50, ErrorMessage = "Prezime može imati najviše 50 znakova.")]
    public string LastName { get; set; } = "";

    [Required(ErrorMessage = "Korisničko ime je obavezno.")]
    [RegularExpression("^[a-zA-Z0-9._]{3,50}$",
        ErrorMessage = "Korisničko ime ima 3–50 znakova: slova, cifre, tačka i donja crta.")]
    public string Username { get; set; } = "";

    [Required(ErrorMessage = "Email je obavezan.")]
    [MaxLength(256, ErrorMessage = "Email može imati najviše 256 znakova.")]
    [EmailAddress(ErrorMessage = "Email nije u ispravnom formatu (npr. ime@domena.ba).")]
    public string Email { get; set; } = "";
}
