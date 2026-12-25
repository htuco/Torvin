using System.Globalization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Notifications;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Reports;

public interface IReportService
{
    Task<TransactionReportSummaryResponse> GetTransactionSummaryAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken = default);

    Task<ReportFile> GetTransactionPdfAsync(AdminTransactionSearchObject search, CancellationToken cancellationToken = default);

    Task<CardReportSummaryResponse> GetCardSummaryAsync(AdminCardSearchObject search,
        CancellationToken cancellationToken = default);

    Task<ReportFile> GetCardPdfAsync(AdminCardSearchObject search, CancellationToken cancellationToken = default);

    Task<StatementPreviewResponse> GetStatementPreviewAsync(StatementSearchObject search,
        CancellationToken cancellationToken = default);

    Task<ReportFile> GetStatementPdfAsync(StatementSearchObject search, CancellationToken cancellationToken = default);
}

public sealed record ReportFile(byte[] Content, string FileName);

// Dva PDF izvještaja admina (upute §2, prijava §4.1): transakcije i stanje kartica. Filteri su isti kao u admin
// listama (AdminFilter), pa je izvještaj tačno prikazani skup. Pregled računa zbirove u bazi, a PDF iz redova koje
// prikazuje, istim grupisanjem, pa su za iste podatke zbirovi isti. PDF se pravi u zahtjevu: admin čeka fajl, a limit redova ga drži kratkim
public sealed partial class ReportService(TorvinDbContext context, ICurrentUserService currentUser, ILogger<ReportService> logger)
    : IReportService
{
    public const int MaxRows = 10_000;

    // Dopuna nema karticu ni korisnika koji šalje, pa u izvještaju i izvodu umjesto druge strane piše ko dodaje novac
    public const string TopUpSource = "Administrator";

    public static string TooManyRows(int count) =>
        $"Izvještaj ima {ReportLayout.Count(count)} stavki, a najviše je {ReportLayout.Count(MaxRows)}. Suzite filtere.";

    public async Task<TransactionReportSummaryResponse> GetTransactionSummaryAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = TransactionService.AdminFilter(context.Transactions.AsNoTracking(), search);
        var groups = await query
            .GroupBy(t => new { Type = t.TransactionType.Name, Status = t.TransactionStatus.Name, Currency = t.Currency.Code })
            .OrderBy(g => g.Key.Type).ThenBy(g => g.Key.Status).ThenBy(g => g.Key.Currency)
            .Select(g => new TransactionReportGroupResponse(g.Key.Type, g.Key.Status, g.Key.Currency, g.Count(),
                g.Sum(t => t.Amount)))
            .ToListAsync(cancellationToken);

        // Grupa ima najviše nekoliko desetina, pa se broj i ukupno po valuti saberu iz njih
        return new TransactionReportSummaryResponse(groups.Sum(g => g.Count), MaxRows, groups,
            Totals(groups.Select(g => (g.CurrencyCode, g.Amount))));
    }

    public async Task<ReportFile> GetTransactionPdfAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var report = await BuildTransactionReportAsync(search, cancellationToken);
        var content = ReportLayout.Generate(new TransactionReportDocument(report));
        logger.LogInformation("Admin {AdminId} je napravio izvještaj transakcija sa {Count} stavki.",
            currentUser.UserId, report.Summary.Count);
        return new ReportFile(content, TransactionFileName(search));
    }

    public async Task<CardReportSummaryResponse> GetCardSummaryAsync(AdminCardSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = CardService.AdminFilter(context.Cards.AsNoTracking(), search);
        var groups = await query
            .GroupBy(c => new { Status = c.CardStatus.Name, Type = c.CardType.Name, Currency = c.Currency.Code })
            .OrderBy(g => g.Key.Status).ThenBy(g => g.Key.Type).ThenBy(g => g.Key.Currency)
            .Select(g => new CardReportGroupResponse(g.Key.Status, g.Key.Type, g.Key.Currency, g.Count(),
                g.Sum(c => c.Balance)))
            .ToListAsync(cancellationToken);

        return new CardReportSummaryResponse(groups.Sum(g => g.Count), MaxRows, groups,
            Totals(groups.Select(g => (g.CurrencyCode, g.Balance))));
    }

    public async Task<ReportFile> GetCardPdfAsync(AdminCardSearchObject search, CancellationToken cancellationToken = default)
    {
        var report = await BuildCardReportAsync(search, cancellationToken);
        var content = ReportLayout.Generate(new CardReportDocument(report));
        logger.LogInformation("Admin {AdminId} je napravio izvještaj stanja kartica sa {Count} stavki.",
            currentUser.UserId, report.Summary.Count);
        return new ReportFile(content, $"stanje-kartica_{FileDate(NextRunCalculator.LocalDate(DateTime.UtcNow))}.pdf");
    }

    // Sve što PDF prikazuje: redovi (samo kolone koje PDF ima) i zbirovi iz tih istih redova, istim grupisanjem kao
    // pregled. Zbirovi iz posebnog upita bi se razišli s tabelom kad transakcija nastane između dva upita. Broj se
    // provjerava prije čitanja redova, da preveliki izvještaj ne učita redove u memoriju
    internal async Task<TransactionReport> BuildTransactionReportAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken)
    {
        var query = TransactionService.AdminFilter(context.Transactions.AsNoTracking(), search);
        EnsureWithinLimit(await query.CountAsync(cancellationToken));

        var rows = await query
            .OrderByDescending(t => t.CreatedAt)
            .ThenByDescending(t => t.Id)
            .Select(t => new TransactionReportRow(
                t.CreatedAt,
                t.ReferenceNumber,
                t.TransactionType.Code == TransactionTypeCodes.TopUp
                    ? TopUpSource
                    : t.SenderUser.FirstName + " " + t.SenderUser.LastName,
                t.ReceiverUser.FirstName + " " + t.ReceiverUser.LastName,
                t.TransactionType.Name,
                t.TransactionStatus.Name,
                t.Amount,
                t.Currency.Code))
            .Take(MaxRows)
            .ToListAsync(cancellationToken);

        List<TransactionReportGroupResponse> groups = [.. rows
            .GroupBy(r => (Type: r.TypeName, Status: r.StatusName, Currency: r.CurrencyCode))
            .OrderBy(g => g.Key.Type, StringComparer.CurrentCulture)
            .ThenBy(g => g.Key.Status, StringComparer.CurrentCulture)
            .ThenBy(g => g.Key.Currency, StringComparer.Ordinal)
            .Select(g => new TransactionReportGroupResponse(g.Key.Type, g.Key.Status, g.Key.Currency, g.Count(),
                g.Sum(r => r.Amount)))];
        var summary = new TransactionReportSummaryResponse(rows.Count, MaxRows, groups,
            Totals(groups.Select(g => (g.CurrencyCode, g.Amount))));

        var header = await HeaderAsync("Izvještaj transakcija", await TransactionParametersAsync(search, cancellationToken),
            cancellationToken);
        return new TransactionReport(header, summary, rows);
    }

    // Isto kao kod transakcija: zbirovi iz istih redova koje PDF prikazuje, pa balans u tabeli i u zbiru ne može
    // biti različit ako se kartica promijeni između dva upita
    internal async Task<CardReport> BuildCardReportAsync(AdminCardSearchObject search, CancellationToken cancellationToken)
    {
        var query = CardService.AdminFilter(context.Cards.AsNoTracking(), search);
        EnsureWithinLimit(await query.CountAsync(cancellationToken));

        // Redovi idu redom grupa (status, tip), pa vlasnik, da se kartice čitaju ispod svoje grupe
        var rows = await query
            .OrderBy(c => c.CardStatus.Name).ThenBy(c => c.CardType.Name)
            .ThenBy(c => c.User.LastName).ThenBy(c => c.User.FirstName).ThenBy(c => c.Id)
            .Select(c => new CardReportRow(
                c.User.FirstName + " " + c.User.LastName,
                c.Last4Digits,
                c.CardType.Name,
                c.CardStatus.Name,
                c.Currency.Code,
                c.Balance))
            .Take(MaxRows)
            .ToListAsync(cancellationToken);

        List<CardReportGroupResponse> groups = [.. rows
            .GroupBy(r => (Status: r.StatusName, Type: r.TypeName, Currency: r.CurrencyCode))
            .OrderBy(g => g.Key.Status, StringComparer.CurrentCulture)
            .ThenBy(g => g.Key.Type, StringComparer.CurrentCulture)
            .ThenBy(g => g.Key.Currency, StringComparer.Ordinal)
            .Select(g => new CardReportGroupResponse(g.Key.Status, g.Key.Type, g.Key.Currency, g.Count(),
                g.Sum(r => r.Balance)))];
        var summary = new CardReportSummaryResponse(rows.Count, MaxRows, groups,
            Totals(groups.Select(g => (g.CurrencyCode, g.Balance))));

        var header = await HeaderAsync("Izvještaj stanja kartica", await CardParametersAsync(search, cancellationToken),
            cancellationToken);
        return new CardReport(header, summary, rows);
    }

    // Ime fajla po lokalnim danima. Kraj perioda je isključiv (početak dana poslije zadnjeg), pa je zadnji dan dan prije
    internal static string TransactionFileName(AdminTransactionSearchObject search)
    {
        var from = search.DateFrom is { } dateFrom ? FileDate(NextRunCalculator.LocalDate(dateFrom.UtcDateTime)) : null;
        var to = search.DateTo is { } dateTo ? FileDate(NextRunCalculator.LocalDate(dateTo.UtcDateTime).AddDays(-1)) : null;
        return (from, to) switch
        {
            (null, null) => "transakcije_svi-datumi.pdf",
            (_, null) => $"transakcije_od-{from}.pdf",
            (null, _) => $"transakcije_do-{to}.pdf",
            _ => $"transakcije_{from}_{to}.pdf",
        };
    }

    private static void EnsureWithinLimit(int count)
    {
        if (count > MaxRows)
        {
            throw new BusinessException(TooManyRows(count));
        }
    }

    private static IReadOnlyList<CurrencyBalanceResponse> Totals(IEnumerable<(string CurrencyCode, decimal Amount)> groups) =>
        [.. groups.GroupBy(g => g.CurrencyCode)
            .OrderBy(g => g.Key)
            .Select(g => new CurrencyBalanceResponse(g.Key, g.Sum(x => x.Amount)))];

    private async Task<ReportHeader> HeaderAsync(string title, IReadOnlyList<string> parameters,
        CancellationToken cancellationToken)
    {
        var adminId = currentUser.UserId;
        var generatedBy = await context.Users.AsNoTracking()
            .Where(u => u.Id == adminId)
            .Select(u => u.FirstName + " " + u.LastName)
            .SingleAsync(cancellationToken);
        var now = TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, NextRunCalculator.Zone);
        return new ReportHeader(title, parameters, now, generatedBy);
    }

    // Parametri kao čitljiv tekst za zaglavlje. Nazivi se čitaju samo za zadane filtere
    private async Task<IReadOnlyList<string>> TransactionParametersAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken)
    {
        var from = search.DateFrom is { } dateFrom ? DisplayDate(NextRunCalculator.LocalDate(dateFrom.UtcDateTime)) : null;
        var to = search.DateTo is { } dateTo ? DisplayDate(NextRunCalculator.LocalDate(dateTo.UtcDateTime).AddDays(-1)) : null;
        List<string> parameters = [$"Period: {(from, to) switch
        {
            (null, null) => "svi datumi",
            (_, null) => $"od {from}",
            (null, _) => $"do {to}",
            _ => $"{from} – {to}",
        }}"];

        parameters.Add($"Tip: {(search.TransactionTypeId is { } typeId
            ? await context.TransactionTypes.AsNoTracking().Where(t => t.Id == typeId).Select(t => t.Name)
                .FirstOrDefaultAsync(cancellationToken) ?? "nepoznat"
            : "svi")}");
        parameters.Add($"Status: {(search.TransactionStatusId is { } statusId
            ? await context.TransactionStatuses.AsNoTracking().Where(s => s.Id == statusId).Select(s => s.Name)
                .FirstOrDefaultAsync(cancellationToken) ?? "nepoznat"
            : "svi")}");

        if (search.UserId is { } userId)
        {
            parameters.Add($"Korisnik: {await UserNameAsync(userId, cancellationToken)}");
        }

        if (search.AmountFrom is not null || search.AmountTo is not null)
        {
            var amountFrom = search.AmountFrom is { } min ? $"od {Number(min)} " : "";
            var amountTo = search.AmountTo is { } max ? $"do {Number(max)}" : "";
            parameters.Add($"Iznos: {amountFrom}{amountTo}".TrimEnd());
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            parameters.Add($"Pretraga: „{search.Fts.Trim()}“");
        }

        return parameters;
    }

    private async Task<IReadOnlyList<string>> CardParametersAsync(AdminCardSearchObject search,
        CancellationToken cancellationToken)
    {
        List<string> parameters =
        [
            $"Status: {(search.CardStatusId is { } statusId
                ? await context.CardStatuses.AsNoTracking().Where(s => s.Id == statusId).Select(s => s.Name)
                    .FirstOrDefaultAsync(cancellationToken) ?? "nepoznat"
                : "svi")}",
            $"Tip: {(search.CardTypeId is { } typeId
                ? await context.CardTypes.AsNoTracking().Where(t => t.Id == typeId).Select(t => t.Name)
                    .FirstOrDefaultAsync(cancellationToken) ?? "nepoznat"
                : "svi")}",
        ];

        if (search.CurrencyId is { } currencyId)
        {
            parameters.Add($"Valuta: {await context.Currencies.AsNoTracking().Where(c => c.Id == currencyId)
                .Select(c => c.Code).FirstOrDefaultAsync(cancellationToken) ?? "nepoznata"}");
        }

        if (search.IsReported is { } reported)
        {
            parameters.Add($"Prijavljene (izgubljene i ukradene): {(reported ? "da" : "ne")}");
        }

        if (search.UserId is { } userId)
        {
            parameters.Add($"Korisnik: {await UserNameAsync(userId, cancellationToken)}");
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            parameters.Add($"Pretraga: „{search.Fts.Trim()}“");
        }

        return parameters;
    }

    private async Task<string> UserNameAsync(int userId, CancellationToken cancellationToken) =>
        await context.Users.AsNoTracking()
            .Where(u => u.Id == userId)
            .Select(u => u.FirstName + " " + u.LastName)
            .FirstOrDefaultAsync(cancellationToken) ?? "nepoznat";

    private static string FileDate(DateOnly date) => date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    private static string DisplayDate(DateOnly date) => date.ToString("dd.MM.yyyy", CultureInfo.InvariantCulture);

    private static string Number(decimal value) => value.ToString("N2", NotificationTemplates.AmountFormat);
}
