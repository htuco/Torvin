using System.Globalization;
using Microsoft.AspNetCore.Http;
using Torvin.Model.Exceptions;

namespace Torvin.Services.Images;

// Provjera uploadovane slike (upute §5). Tip iz zaglavlja šalje klijent i može lagati, pa se sadržaj provjerava i po
// prvim bajtovima (magic bytes). Tip u bazi je onaj iz bajtova, pa slika uvijek ide nazad s tačnim Content-Type
public static class ImageUpload
{
    public const string Field = "image";

    public const string ImageRequired = "Slika je obavezna.";
    public const string ImageTooLarge = "Slika je prevelika. Najveća dozvoljena veličina je {0} MB.";
    public const string ImageInvalid = "Slika mora biti JPEG, PNG ili WebP.";

    public const string Jpeg = "image/jpeg";
    public const string Png = "image/png";
    public const string WebP = "image/webp";

    private static readonly string[] AllowedTypes = [Jpeg, Png, WebP];

    private static readonly byte[] JpegSignature = [0xFF, 0xD8, 0xFF];
    private static readonly byte[] PngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    private static readonly byte[] RiffSignature = "RIFF"u8.ToArray();
    private static readonly byte[] WebPSignature = "WEBP"u8.ToArray();

    public static async Task<(byte[] Data, string ContentType)> ReadAsync(IFormFile? file, int maxBytes,
        CancellationToken cancellationToken = default)
    {
        if (file is null || file.Length == 0)
        {
            throw ValidationException.ForField(Field, ImageRequired);
        }

        // Veličina se provjerava prije čitanja, da se prevelik fajl ne učitava u memoriju
        if (file.Length > maxBytes)
        {
            // Decimalni zarez, kao u ostalim porukama (0,5 MB)
            var megabytes = (maxBytes / 1024m / 1024m).ToString("0.#", CultureInfo.InvariantCulture).Replace('.', ',');
            throw ValidationException.ForField(Field, string.Format(CultureInfo.InvariantCulture, ImageTooLarge, megabytes));
        }

        var declaredType = file.ContentType?.Trim().ToLowerInvariant();
        if (!AllowedTypes.Contains(declaredType))
        {
            throw ValidationException.ForField(Field, ImageInvalid);
        }

        using var stream = new MemoryStream((int)file.Length);
        await file.CopyToAsync(stream, cancellationToken);
        var data = stream.ToArray();

        // Tekst preimenovan u .png ili PNG poslan kao image/jpeg ne prolazi
        var detectedType = DetectType(data);
        if (detectedType is null || detectedType != declaredType)
        {
            throw ValidationException.ForField(Field, ImageInvalid);
        }

        return (data, detectedType);
    }

    public static string? DetectType(ReadOnlySpan<byte> data)
    {
        if (data.StartsWith(JpegSignature))
        {
            return Jpeg;
        }

        if (data.StartsWith(PngSignature))
        {
            return Png;
        }

        // WebP: "RIFF", četiri bajta veličine, pa "WEBP"
        if (data.Length >= 12 && data.StartsWith(RiffSignature) && data[8..12].SequenceEqual(WebPSignature))
        {
            return WebP;
        }

        return null;
    }
}
