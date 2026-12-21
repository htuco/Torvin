using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using Torvin.Model.Responses;
using Torvin.Services.Reports;

namespace Torvin.Tests;

// Rute izvještaja kroz cijeli API: samo admin, PDF dolazi kao fajl s imenom, a pregled kao JSON bez redova
[Collection(ApiCollection.Name)]
public class AdminReportsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private static readonly string[] Paths =
    [
        "/admin/reports/transactions/preview", "/admin/reports/transactions/pdf",
        "/admin/reports/cards/preview", "/admin/reports/cards/pdf",
    ];

    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<string> TokenAsync(HttpClient client, string username, string app)
    {
        var response = await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
    }

    private static HttpRequestMessage Get(string path, string? token)
    {
        var request = new HttpRequestMessage(HttpMethod.Get, path);
        if (token is not null)
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }

        return request;
    }

    [Fact]
    public async Task Reports_RejectUserRoleAndAnonymous()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.UserUsername, "Mobile");

        foreach (var path in Paths)
        {
            Assert.Equal(HttpStatusCode.Forbidden, (await client.SendAsync(Get(path, token))).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await client.SendAsync(Get(path, null))).StatusCode);
        }
    }

    [Fact]
    public async Task TransactionPdf_IsFileWithNameFromPeriod()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");

        var response = await client.SendAsync(Get(
            "/admin/reports/transactions/pdf?dateFrom=2026-04-01T00:00:00%2B02:00&dateTo=2026-05-01T00:00:00%2B02:00", token));

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal("application/pdf", response.Content.Headers.ContentType?.MediaType);
        Assert.Equal("transakcije_2026-04-01_2026-04-30.pdf", response.Content.Headers.ContentDisposition?.FileName);
        Assert.Equal("%PDF", Encoding.ASCII.GetString(await response.Content.ReadAsByteArrayAsync(), 0, 4));
    }

    [Fact]
    public async Task Previews_AreJsonWithLimit_AndInvalidPeriodIs400()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");

        var transactions = await client.SendAsync(Get("/admin/reports/transactions/preview", token));
        Assert.Equal(ReportService.MaxRows,
            (await transactions.Content.ReadFromJsonAsync<TransactionReportSummaryResponse>())!.MaxRows);
        var cards = await client.SendAsync(Get("/admin/reports/cards/preview", token));
        Assert.Equal(ReportService.MaxRows, (await cards.Content.ReadFromJsonAsync<CardReportSummaryResponse>())!.MaxRows);

        var invalid = await client.SendAsync(Get(
            "/admin/reports/transactions/pdf?amountFrom=10&amountTo=1", token));
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);
    }
}
