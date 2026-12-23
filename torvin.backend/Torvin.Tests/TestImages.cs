using System.Text;
using Microsoft.AspNetCore.Http;

namespace Torvin.Tests;

// Najkraći sadržaj koji prolazi provjeru magic bytes za svaki dozvoljeni tip, i lažna slika (tekst)
internal static class TestImages
{
    public const int MaxBytes = 200_000;

    public static byte[] Png() => [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];

    public static byte[] Jpeg() => [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4];

    public static byte[] WebP() => [.. "RIFF"u8, 4, 0, 0, 0, .. "WEBP"u8, 1, 2];

    public static byte[] Text() => Encoding.UTF8.GetBytes("ovo nije slika");

    public static IFormFile File(byte[] data, string contentType, string fileName = "slika.png") =>
        new FormFile(new MemoryStream(data), 0, data.Length, "image", fileName)
        {
            Headers = new HeaderDictionary(),
            ContentType = contentType,
        };
}
