using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Responses;
using Torvin.Services.Database;

namespace Torvin.Tests;

[Collection(ApiCollection.Name)]
public class DashboardApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpClient> ClientAsync(string? username, string app)
    {
        var client = factory.CreateClient();
        if (username is null)
        {
            return client;
        }

        var login = await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });
        login.EnsureSuccessStatusCode();
        var token = (await login.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized()
    {
        var client = await ClientAsync(null, "Mobile");

        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync("/dashboard")).StatusCode);
    }

    [Fact]
    public async Task Admin_IsForbidden()
    {
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/dashboard")).StatusCode);
    }

    [Fact]
    public async Task User_GetsBalancesCardsAndRecentTransactions()
    {
        using (var scope = factory.Services.CreateScope())
        {
            var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
            var me = await context.Users.SingleAsync(u => u.Username == ApiFactory.UserUsername);
            await TestCards.AddAsync(context, me, 42.5m, isDefault: true, last4: "9876");
        }

        var client = await ClientAsync(ApiFactory.UserUsername, "Mobile");

        var response = await client.GetAsync("/dashboard");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var balance = Assert.Single(body.GetProperty("balances").EnumerateArray());
        Assert.Equal("BAM", balance.GetProperty("currencyCode").GetString());
        Assert.Equal(42.5m, balance.GetProperty("total").GetDecimal());
        Assert.Equal("9876", Assert.Single(body.GetProperty("cards").EnumerateArray()).GetProperty("last4Digits").GetString());
        Assert.Empty(body.GetProperty("recentTransactions").EnumerateArray());
    }
}
