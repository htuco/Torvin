using System.Security.Cryptography;

namespace Torvin.Services.Security;

// Privremena lozinka administratora. Zadovoljava politiku lozinke, a nema znakova koji se pri prepisivanju miješaju
// (0 i O, 1, l i I)
public static class PasswordGenerator
{
    public const int Length = 16;

    private const string Upper = "ABCDEFGHJKLMNPQRSTUVWXYZ";
    private const string Lower = "abcdefghijkmnpqrstuvwxyz";
    private const string Digits = "23456789";
    private const string Special = "!#$%*+-?@";

    public static string New()
    {
        // Po jedan znak svake vrste, ostatak bilo koji, pa se redoslijed promiješa da vrsta ne otkriva mjesto
        var characters = RandomNumberGenerator.GetString(Upper, 1)
            + RandomNumberGenerator.GetString(Lower, 1)
            + RandomNumberGenerator.GetString(Digits, 1)
            + RandomNumberGenerator.GetString(Special, 1)
            + RandomNumberGenerator.GetString(Upper + Lower + Digits + Special, Length - 4);
        var shuffled = characters.ToCharArray();
        RandomNumberGenerator.Shuffle<char>(shuffled);
        return new string(shuffled);
    }
}
