using System.Text;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Reports;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Zbirovi izvještaja su GroupBy po tipu, statusu i valuti koji mora prevesti SQL Server, a skup mora biti isti kao u
// admin listi. Baza je zajednička za kolekciju, pa svaki test filtrira po svom korisniku
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class ReportServiceSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static ReportService Reports(TorvinDbContext context, int adminId) =>
        new(context, new FixedCurrentUser(adminId), NullLogger<ReportService>.Instance);

    private static string Name(string prefix) => $"{prefix}.{Guid.NewGuid():N}"[..30];

    [Fact]
    public async Task TransactionReport_SummaryMatchesListAndPdfUsesSameTotals()
    {
        int adminId, userId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            var user = await TestUsers.AddAsync(context, Name("rep"), AppRoles.User);
            var other = await TestUsers.AddAsync(context, Name("oth"), AppRoles.User);
            userId = user.Id;
            var bam = await TestCards.AddAsync(context, user, 0m, last4: "1001");
            var otherBam = await TestCards.AddAsync(context, other, 0m, last4: "1002");
            var eur = await TestCards.AddAsync(context, user, 0m, currencyCode: CurrencyCodes.EUR, last4: "1003");
            var otherEur = await TestCards.AddAsync(context, other, 0m, currencyCode: CurrencyCodes.EUR, last4: "1004");
            await TestTransactions.AddAsync(context, bam, otherBam, 100m);
            await TestTransactions.AddAsync(context, otherBam, bam, 50m);
            await TestTransactions.AddAsync(context, bam, otherBam, 30m, statusCode: TransactionStatusCodes.Failed);
            await TestTransactions.AddAsync(context, eur, otherEur, 7.5m);
        }

        await using var check = database.CreateContext();
        var search = new AdminTransactionSearchObject { UserId = userId };
        var reports = Reports(check, adminId);
        var summary = await reports.GetTransactionSummaryAsync(search);

        var list = await new TransactionService(check, new FixedCurrentUser(adminId), new FakeMessagePublisher(),
            new AuditService(check, new HttpContextAccessor()), NullLogger<TransactionService>.Instance)
            .GetAllAsync(search);
        Assert.Equal(list.TotalCount, summary.Count);
        Assert.Equal(4, summary.Count);
        Assert.Equal([(CurrencyCodes.BAM, 180m), (CurrencyCodes.EUR, 7.5m)],
            summary.Totals.Select(t => (t.CurrencyCode, t.Total)));
        var completedBam = Assert.Single(summary.Groups, g => g.CurrencyCode == CurrencyCodes.BAM && g.Count == 2);
        Assert.Equal(150m, completedBam.Amount);

        var report = await reports.BuildTransactionReportAsync(search, CancellationToken.None);
        AssertSameSummary(summary.Count, summary.Groups, summary.Totals,
            report.Summary.Count, report.Summary.Groups, report.Summary.Totals);
        Assert.Equal(summary.Count, report.Rows.Count);
        Assert.Equal(summary.Totals.Select(t => t.Total),
            report.Rows.GroupBy(r => r.CurrencyCode).OrderBy(g => g.Key).Select(g => g.Sum(r => r.Amount)));
        Assert.Contains(report.Header.Parameters, p => p.StartsWith("Korisnik: Test ", StringComparison.Ordinal));

        var pdf = await reports.GetTransactionPdfAsync(search);
        Assert.Equal("%PDF", Encoding.ASCII.GetString(pdf.Content, 0, 4));
        Assert.Equal("transakcije_svi-datumi.pdf", pdf.FileName);
    }

    [Fact]
    public async Task CardReport_GroupsByStatusTypeAndCurrency()
    {
        int adminId, userId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            var user = await TestUsers.AddAsync(context, Name("crd"), AppRoles.User);
            userId = user.Id;
            await TestCards.AddAsync(context, user, 10m, last4: "2001");
            await TestCards.AddAsync(context, user, 5.25m, last4: "2002");
            await TestCards.AddAsync(context, user, 3m, CardStatusCodes.Blocked, last4: "2003");
            await TestCards.AddAsync(context, user, 8m, currencyCode: CurrencyCodes.USD, last4: "2004");
        }

        await using var check = database.CreateContext();
        var reports = Reports(check, adminId);
        var search = new AdminCardSearchObject { UserId = userId };
        var summary = await reports.GetCardSummaryAsync(search);

        Assert.Equal(4, summary.Count);
        Assert.Equal(3, summary.Groups.Count);
        Assert.Equal([(CurrencyCodes.BAM, 18.25m), (CurrencyCodes.USD, 8m)],
            summary.Totals.Select(t => (t.CurrencyCode, t.Total)));
        var activeBam = Assert.Single(summary.Groups, g => g.CurrencyCode == CurrencyCodes.BAM && g.Count == 2);
        Assert.Equal(15.25m, activeBam.Balance);

        var report = await reports.BuildCardReportAsync(search, CancellationToken.None);
        AssertSameSummary(summary.Count, summary.Groups, summary.Totals,
            report.Summary.Count, report.Summary.Groups, report.Summary.Totals);
        Assert.Equal(4, report.Rows.Count);

        var pdf = await reports.GetCardPdfAsync(search);
        Assert.Equal("%PDF", Encoding.ASCII.GetString(pdf.Content, 0, 4));
        Assert.StartsWith("stanje-kartica_", pdf.FileName);
    }

    [Fact]
    public async Task ReportedCards_AreLostAndStolen_InListAndReport()
    {
        int adminId;
        var owner = Name("rep");
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            var user = await TestUsers.AddAsync(context, owner, AppRoles.User);
            await TestCards.AddAsync(context, user, 1m, last4: "2101");
            await TestCards.AddAsync(context, user, 2m, CardStatusCodes.Blocked, last4: "2102");
            await TestCards.AddAsync(context, user, 3m, CardStatusCodes.Lost, last4: "2103");
            await TestCards.AddAsync(context, user, 4m, CardStatusCodes.Stolen, last4: "2104");
        }

        await using var check = database.CreateContext();
        // Vlasnik se traži punim imenom, kako ga admin upiše
        Task<List<string>> Last4Async(bool? reported) => CardService
            .AdminFilter(check.Cards.AsNoTracking(), new AdminCardSearchObject { Fts = $"Test {owner}", IsReported = reported })
            .OrderBy(c => c.Last4Digits).Select(c => c.Last4Digits).ToListAsync();

        Assert.Equal(["2101", "2102", "2103", "2104"], await Last4Async(null));
        Assert.Equal(["2103", "2104"], await Last4Async(true));
        Assert.Equal(["2101", "2102"], await Last4Async(false));

        var report = await Reports(check, adminId).BuildCardReportAsync(
            new AdminCardSearchObject { Fts = $"Test {owner}", IsReported = true }, CancellationToken.None);
        Assert.Equal(2, report.Summary.Count);
        Assert.Contains("Prijavljene (izgubljene i ukradene): da", report.Header.Parameters);
    }

    // Odgovori su zapisi s listama, a lista se poredi po referenci, pa se dijelovi porede posebno. Pregled grupiše u
    // bazi, a PDF iz redova, pa se grupe porede bez obzira na redoslijed (collation baze i kultura procesa se razlikuju)
    private static void AssertSameSummary<TGroup>(int count, IEnumerable<TGroup> groups,
        IEnumerable<Torvin.Model.Responses.CurrencyBalanceResponse> totals, int otherCount, IEnumerable<TGroup> otherGroups,
        IEnumerable<Torvin.Model.Responses.CurrencyBalanceResponse> otherTotals)
    {
        Assert.Equal(count, otherCount);
        Assert.Equal(groups.OrderBy(g => g!.ToString(), StringComparer.Ordinal),
            otherGroups.OrderBy(g => g!.ToString(), StringComparer.Ordinal));
        Assert.Equal(totals, otherTotals);
    }
}
