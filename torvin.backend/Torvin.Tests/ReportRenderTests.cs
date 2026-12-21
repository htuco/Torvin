using System.Text;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Reports;

namespace Torvin.Tests;

// Render PDF-a i pravila bez baze: font s dijakriticima, znak kojeg font nema, ime fajla po lokalnim danima i poruka
// za preveliki izvještaj. Podešavanje QuestPDF-a je globalno, pa ga svaki test rendera postavi sam (testovi jedne
// klase idu jedan za drugim)
public class ReportRenderTests
{
    // U aplikaciji je greška za znak koji fali isključena. Ovdje se uključuje, da test padne ako fontu fali naše slovo
    private static void FailOnMissingGlyphs(bool fail)
    {
        ReportLayout.EnsureConfigured();
        QuestPDF.Settings.ThrowOnMissingTextGlyphs = fail;
    }

    private static readonly ReportHeader Header = new("Izvještaj transakcija",
        ["Period: 01.04.2026 – 30.04.2026", "Tip: svi", "Pretraga: „Šćepanović“"],
        new DateTime(2026, 5, 5, 14, 20, 0), "Đorđe Čolić");

    [Fact]
    public void TransactionReport_RendersPdfWithBosnianLetters()
    {
        FailOnMissingGlyphs(true);
        var summary = new TransactionReportSummaryResponse(2, ReportService.MaxRows,
            [new TransactionReportGroupResponse("Prenos", "Izvršena", CurrencyCodes.BAM, 2, 1245m)],
            [new CurrencyBalanceResponse(CurrencyCodes.BAM, 1245m)]);
        var rows = new List<TransactionReportRow>
        {
            new(new DateTime(2026, 4, 30, 21, 30, 0), "TRV20260430000001", "Šemsa Žujo", "Ćazim Đozić", "Prenos",
                "Izvršena", 1000m, CurrencyCodes.BAM),
            new(new DateTime(2026, 4, 1, 8, 0, 0), "TRV20260401000002", "Ćazim Đozić", "Šemsa Žujo", "Prenos",
                "Izvršena", 245m, CurrencyCodes.BAM),
        };

        var pdf = ReportLayout.Generate(new TransactionReportDocument(new TransactionReport(Header, summary, rows)));

        Assert.Equal("%PDF", Encoding.ASCII.GetString(pdf, 0, 4));
    }

    [Fact]
    public void CardReport_RendersEmptyAndFullReport()
    {
        FailOnMissingGlyphs(true);
        var empty = new CardReport(Header with { Title = "Izvještaj stanja kartica" },
            new CardReportSummaryResponse(0, ReportService.MaxRows, [], []), []);
        var full = new CardReport(Header with { Title = "Izvještaj stanja kartica" },
            new CardReportSummaryResponse(1, ReportService.MaxRows,
                [new CardReportGroupResponse("Blokirana", "Debitna", CurrencyCodes.EUR, 1, 12.5m)],
                [new CurrencyBalanceResponse(CurrencyCodes.EUR, 12.5m)]),
            [new CardReportRow("Šemsa Žujo", "4821", "Debitna", "Blokirana", CurrencyCodes.EUR, 12.5m)]);

        Assert.Equal("%PDF", Encoding.ASCII.GetString(ReportLayout.Generate(new CardReportDocument(empty)), 0, 4));
        Assert.Equal("%PDF", Encoding.ASCII.GetString(ReportLayout.Generate(new CardReportDocument(full)), 0, 4));
    }

    // Ime s emojijem (registracija ga ne zabranjuje) ne smije oboriti izvještaj: znak postaje prazan kvadrat
    [Fact]
    public void CharacterMissingFromFont_DoesNotFailTheReport()
    {
        FailOnMissingGlyphs(false);
        var report = new CardReport(Header, new CardReportSummaryResponse(1, ReportService.MaxRows,
                [new CardReportGroupResponse("Aktivna", "Debitna", CurrencyCodes.BAM, 1, 1m)],
                [new CurrencyBalanceResponse(CurrencyCodes.BAM, 1m)]),
            [new CardReportRow("Ana 😀 Kovač 漢字", "4821", "Debitna", "Aktivna", CurrencyCodes.BAM, 1m)]);

        Assert.Equal("%PDF", Encoding.ASCII.GetString(ReportLayout.Generate(new CardReportDocument(report)), 0, 4));
    }

    // Klijent šalje početak prvog dana i početak dana poslije zadnjeg (isključivo), po Sarajevu (UTC+2 ljeti)
    [Theory]
    [InlineData("2026-04-01T00:00:00+02:00", "2026-05-01T00:00:00+02:00", "transakcije_2026-04-01_2026-04-30.pdf")]
    [InlineData(null, null, "transakcije_svi-datumi.pdf")]
    [InlineData("2026-04-01T00:00:00+02:00", null, "transakcije_od-2026-04-01.pdf")]
    [InlineData(null, "2026-05-01T00:00:00+02:00", "transakcije_do-2026-04-30.pdf")]
    public void TransactionFileName_UsesLocalDaysAndInclusiveEnd(string? from, string? to, string expected)
    {
        var search = new AdminTransactionSearchObject
        {
            DateFrom = from is null ? null : DateTimeOffset.Parse(from, System.Globalization.CultureInfo.InvariantCulture),
            DateTo = to is null ? null : DateTimeOffset.Parse(to, System.Globalization.CultureInfo.InvariantCulture),
        };

        Assert.Equal(expected, ReportService.TransactionFileName(search));
    }

    [Fact]
    public void TooManyRows_SaysCountAndLimit()
    {
        Assert.Equal("Izvještaj ima 12.345 stavki, a najviše je 10.000. Suzite filtere.", ReportService.TooManyRows(12_345));
    }
}
