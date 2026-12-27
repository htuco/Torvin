using System.Security.Cryptography;

namespace Torvin.Services.Security;

public static class ProfilePhotoKey
{
    public const int Length = 32;

    public static string New() => RandomNumberGenerator.GetHexString(Length, lowercase: true);
}
