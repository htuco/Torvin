namespace Torvin.Model.Constants;

// Nazivi rola u seedu i u [Authorize(Roles = ...)] moraju biti isti
public static class AppRoles
{
    public const string Admin = "Admin";
    public const string User = "User";

    // Radi sve što i administrator, a uz to dodaje i gasi administratore. Njegove odluke administrator ne mijenja
    public const string SystemAdmin = "SystemAdmin";

    // Sistemske uloge: ne preimenuju se i ne brišu, jer su prava vezana za njih
    public static readonly IReadOnlyList<string> All = [Admin, User, SystemAdmin];

    // Za [Authorize(Roles = ...)] na svemu što rade administratori
    public const string Administrators = Admin + "," + SystemAdmin;

    public static bool IsAdministrator(string? role) => role is Admin or SystemAdmin;
}
