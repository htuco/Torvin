namespace Torvin.Services.Database.Entities;

public class User : BaseEntity
{
    public string FirstName { get; set; } = "";
    public string LastName { get; set; } = "";
    public string Username { get; set; } = "";
    public string Email { get; set; } = "";
    public string? PhoneNumber { get; set; }

    public int RoleId { get; set; }
    public Role Role { get; set; } = null!;

    // Admin blokira račun promjenom ovog polja, korisnik se nikad ne briše
    public bool IsActive { get; set; } = true;
    public bool EmailConfirmed { get; set; }
    public int FailedLoginCount { get; set; }
    public DateTime? LockoutEndAt { get; set; }

    // Posljednja uspješna prijava, za admin detalj korisnika
    public DateTime? LastLoginAt { get; set; }

    // Token nosi broj s kojim je izdan. Promjena lozinke ga poveća, pa svi raniji tokeni prestaju važiti
    public int TokenVersion { get; set; }

    // Privremena lozinka koju je dao administrator sistema. Dok je korisnik ne zamijeni, token ne otvara ništa drugo
    public bool MustChangePassword { get; set; }

    public byte[]? ProfileImage { get; set; }
    public string? ProfileImageContentType { get; set; }

    // Nasumična adresa slike, nova uz svaku sliku. Server je šalje samo uz ime osobe, pa se slike ne mogu skidati redom po ID-u
    public string? PhotoKey { get; set; }

    public ICollection<Card> Cards { get; set; } = [];
}
