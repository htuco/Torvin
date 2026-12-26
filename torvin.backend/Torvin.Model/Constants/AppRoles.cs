namespace Torvin.Model.Constants;

// Nazivi rola u seedu i u [Authorize(Roles = ...)] moraju biti isti
public static class AppRoles
{
    public const string Admin = "Admin";
    public const string User = "User";

    // Radi sve što i administrator, a uz to dodaje i gasi administratore. Njegove odluke administrator ne mijenja
    public const string SystemAdmin = "SystemAdmin";

    // Za [Authorize(Roles = ...)] na svemu što rade administratori
    public const string Administrators = Admin + "," + SystemAdmin;

    public static bool IsAdministrator(string? role) => role is Admin or SystemAdmin;
}
