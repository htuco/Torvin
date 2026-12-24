using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Red admin liste korisnika. Status je izveden iz blokade i potvrde emaila
public sealed record UserResponse(
    int Id,
    string FirstName,
    string LastName,
    string Username,
    string Email,
    string? PhoneNumber,
    UserStatus Status,
    int CardCount,
    DateTime CreatedAt,
    DateTime? LastLoginAt,
    string? PhotoUrl) : IHasId;
