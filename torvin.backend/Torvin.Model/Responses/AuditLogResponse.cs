namespace Torvin.Model.Responses;

// Zapis audit traga za admina. Akter je prazan kad akciju izvrši sistem. Stare i nove vrijednosti su JSON samo s
// poljima koja je akcija promijenila (npr. status ili balansi), bez lozinki, kodova i tokena
public sealed record AuditLogResponse(
    int Id,
    string Action,
    string EntityType,
    int EntityId,
    int? ActorUserId,
    string? ActorUserFirstName,
    string? ActorUserLastName,
    string? ActorUserPhotoKey,
    string? ActorUserUsername,
    string? ActorUserRoleName,
    string? OldValues,
    string? NewValues,
    string? Description,
    string? CorrelationId,
    DateTime CreatedAt);
