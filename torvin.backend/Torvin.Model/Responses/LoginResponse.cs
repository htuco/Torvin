namespace Torvin.Model.Responses;

// S MustChangePassword token smije samo promijeniti lozinku i odjaviti se
public sealed record LoginResponse(string Token, DateTime ExpiresAt, string Role, string FirstName, string LastName,
    bool MustChangePassword);
