namespace Torvin.Services.Configuration;

internal static class ConfigRules
{
    public const string NotSet = " nije zadan.";
    public const string ZeroToOne = " mora biti broj između 0 i 1 (decimalna tačka).";

    public const int MinPort = 1;
    public const int MaxPort = 65535;

    // HS256 traži ključ od najmanje 256 bita
    public const int JwtKeyMinLength = 32;
    public const int JwtMinExpiresMinutes = 1;
    public const int JwtMaxExpiresMinutes = 1440;

    // HMAC-SHA256 potpis QR koda, isto 256 bita
    public const int ReceiveCodeKeyMinLength = 32;

    // Zakazivač trajnih naloga: termin je u 08:00, pa je nalog izvršen najkasnije sat poslije
    public const int MinSchedulerIntervalSeconds = 10;
    public const int MaxSchedulerIntervalSeconds = 3600;

    // Slika obavijesti: gornja granica je ispod Kestrelovog limita zahtjeva (30 MB), pa veća slika dobije našu poruku, a ne 413
    public const int MinNewsImageBytes = 102_400;
    public const int MaxNewsImageBytes = 10_485_760;
}
