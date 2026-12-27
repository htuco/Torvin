namespace Torvin.Model.Responses;

// Profil prijavljenog korisnika. PhotoKey vodi na GET /photos/{key}: null je kad nema slike, a mijenja se sa svakom novom
public sealed record ProfileResponse(
    string FirstName,
    string LastName,
    string Username,
    string Email,
    string? PhoneNumber,
    string? PhotoKey);
