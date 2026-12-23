using System.Globalization;
using QuestPDF;
using QuestPDF.Drawing;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;

namespace Torvin.Services.Reports;

// Zajednički izgled PDF-ova (izvještaji admina, kasnije i izvod na mobilnoj): A4, zaglavlje s nazivom, parametrima i
// ko je i kada generisao, pa podnožje s brojem stranice. Font je ugrađen u dll, a sistemski fontovi se ne koriste, pa
// PDF izgleda isto u Dockeru i na Windowsu, s ispravnim dijakriticima
internal static class ReportLayout
{
    public const string FontFamily = "Inter";
    public const string Brand = "#E7000B";
    public const string Muted = "#62748E";
    public const string Line = "#E2E8F0";
    public const string HeaderBackground = "#F1F5F9";

    // Licenca i fontovi se postavljaju jednom po procesu, prije prvog PDF-a. Community licenca je besplatna za
    // pojedince i projekte ispod praga prihoda, kakav je ovaj
    static ReportLayout()
    {
        Settings.License = LicenseType.Community;
        Settings.UseSystemFonts = false;
        Settings.ThrowOnMissingFontFamilies = true;
        // Znak kojeg font nema (emoji u imenu) postaje prazan kvadrat, a ne greška koja bi oborila cijeli izvještaj.
        // Test rendera uključuje grešku, da odmah pokaže ako fontu fali neko naše slovo
        Settings.ThrowOnMissingTextGlyphs = false;

        var assembly = typeof(ReportLayout).Assembly;
        FontManager.RegisterFontFromEmbeddedResource(assembly, "ReportFonts.Inter-Regular.otf");
        FontManager.RegisterFontFromEmbeddedResource(assembly, "ReportFonts.Inter-SemiBold.otf");
    }

    // Jedini ulaz za PDF: pristup ovoj klasi pokrene statički konstruktor, pa su licenca i fontovi postavljeni prije
    // nego što QuestPDF provjeri licencu
    public static byte[] Generate(IDocument document) => document.GeneratePdf();

    // Pokrene statički konstruktor bez generisanja, da test može poslije promijeniti podešavanje
    internal static void EnsureConfigured()
    {
    }

    public static string Count(int count) => count.ToString("N0", Notifications.NotificationTemplates.AmountFormat);

    public static void Page(PageDescriptor page, ReportHeader header, bool landscape, Action<IContainer> content)
    {
        page.Size(landscape ? PageSizes.A4.Landscape() : PageSizes.A4);
        page.Margin(32);
        page.DefaultTextStyle(style => style.FontFamily(FontFamily).FontSize(9).FontColor(Colors.Black));

        page.Header().Element(container => Header(container, header));
        page.Content().PaddingVertical(16).Element(container => content(container));
        page.Footer().AlignCenter().Text(text =>
        {
            text.DefaultTextStyle(style => style.FontColor(Muted));
            text.Span("Stranica ");
            text.CurrentPageNumber();
            text.Span(" od ");
            text.TotalPages();
        });
    }

    // Ćelija zaglavlja tabele: siva podloga i podebljan tekst. Desno poravnanje je za iznose
    public static void HeaderCell(IContainer cell, string text, bool alignRight = false)
    {
        var container = cell.Background(HeaderBackground).PaddingVertical(5).PaddingHorizontal(4);
        (alignRight ? container.AlignRight() : container).Text(text).SemiBold();
    }

    public static IContainer BodyCell(IContainer cell, bool alignRight = false)
    {
        var container = cell.BorderBottom(0.5f).BorderColor(Line).PaddingVertical(4).PaddingHorizontal(4);
        return alignRight ? container.AlignRight() : container;
    }

    public static string DateTime(System.DateTime localTime) =>
        localTime.ToString("dd.MM.yyyy HH:mm", CultureInfo.InvariantCulture);

    private static void Header(IContainer container, ReportHeader header) =>
        container.Column(column =>
        {
            column.Item().Row(row =>
            {
                row.RelativeItem().Text("Torvin").FontSize(16).SemiBold().FontColor(Brand);
                row.RelativeItem().AlignRight().Text(text =>
                {
                    text.DefaultTextStyle(style => style.FontColor(Muted));
                    text.Line($"Generisano: {DateTime(header.GeneratedAtLocal)}");
                    text.Line($"Generisao: {header.GeneratedBy}");
                });
            });
            column.Item().PaddingTop(8).Text(header.Title).FontSize(14).SemiBold();
            column.Item().PaddingTop(4).Text(string.Join("  ·  ", header.Parameters)).FontColor(Muted);
            column.Item().PaddingTop(8).LineHorizontal(0.75f).LineColor(Line);
        });
}
