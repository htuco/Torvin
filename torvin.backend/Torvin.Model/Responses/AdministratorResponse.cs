namespace Torvin.Model.Responses;

// Red liste administratora. MustChangePassword znači da privremena lozinka još nije zamijenjena
public sealed record AdministratorResponse(
    int Id,
    string FirstName,
    string LastName,
    string? PhotoKey,
    string Username,
    string Email,
    bool IsActive,
    bool IsSystemAdmin,
    bool MustChangePassword,
    DateTime CreatedAt,
    DateTime? LastLoginAt) : IHasId;
