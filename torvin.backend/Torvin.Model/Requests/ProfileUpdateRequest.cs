using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

// Lični podaci koje korisnik smije mijenjati. Email, korisničko ime, rola i status se ne primaju (mass assignment)
public sealed class ProfileUpdateRequest
{
    [Required(ErrorMessage = "Ime je obavezno.")]
    [MaxLength(50, ErrorMessage = "Ime može imati najviše 50 znakova.")]
    public string FirstName { get; set; } = "";

    [Required(ErrorMessage = "Prezime je obavezno.")]
    [MaxLength(50, ErrorMessage = "Prezime može imati najviše 50 znakova.")]
    public string LastName { get; set; } = "";

    // Isto pravilo kao pri registraciji
    [RegularExpression(@"^\+?(?:[0-9] ?){5,14}[0-9]$",
        ErrorMessage = "Telefon ima 6–15 cifara, s razmacima između i + na početku po želji (npr. +387 61 234 567).")]
    public string? PhoneNumber { get; set; }
}
