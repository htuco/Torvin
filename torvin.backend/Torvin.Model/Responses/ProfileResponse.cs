namespace Torvin.Model.Responses;

// Profil prijavljenog korisnika. PhotoUrl je null kad nema slike, a mijenja se sa svakom izmjenom (keš klijenta)
public sealed record ProfileResponse(
    string FirstName,
    string LastName,
    string Username,
    string Email,
    string? PhoneNumber,
    string? PhotoUrl);
