using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Torvin.Model.Responses;

namespace Torvin.Tests;

// Rute izvoda kroz cijeli API: samo korisnik, a nepostojeća kartica i neispravan upit nisu 500
[Collection(ApiCollection.Name)]
public class StatementsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private static async Task<HttpStatusCode> GetAsync(HttpClient client, string path, string? token)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, path);
        if (token is not null)
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }

        return (await client.SendAsync(request)).StatusCode;
    }

    private static async Task<string> TokenAsync(HttpClient client, string username, string app)
    {
        var response = await client.PostAsJsonAsync("/auth/login",
            new { login = username, password = TestUsers.Password, app });
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
    }

    [Theory]
    [InlineData("/statements/preview")]
    [InlineData("/statements/pdf")]
    public async Task Statements_RequireUserRoleAndValidQuery(string path)
    {
        using var client = factory.CreateClient();
        var user = await TokenAsync(client, ApiFactory.UserUsername, "Mobile");
        var admin = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");
        const string query = "?cardId=999999&from=2026-01-01&to=2026-01-31";

        Assert.Equal(HttpStatusCode.Unauthorized, await GetAsync(client, path + query, null));
        Assert.Equal(HttpStatusCode.Forbidden, await GetAsync(client, path + query, admin));
        Assert.Equal(HttpStatusCode.NotFound, await GetAsync(client, path + query, user));
        Assert.Equal(HttpStatusCode.BadRequest, await GetAsync(client, path, user));
        Assert.Equal(HttpStatusCode.BadRequest,
            await GetAsync(client, path + "?cardId=1&from=2026-02-01&to=2026-01-01", user));
        Assert.Equal(HttpStatusCode.BadRequest,
            await GetAsync(client, path + "?cardId=1&from=2026-01-01&to=9999-12-31", user));
    }
}
