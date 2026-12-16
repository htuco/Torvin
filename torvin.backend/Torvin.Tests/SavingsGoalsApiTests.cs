using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Database;

namespace Torvin.Tests;

// Ciljevi štednje kroz HTTP: statusi, role i tok kreiranje → uplata → povlačenje → brisanje
[Collection(ApiCollection.Name)]
public class SavingsGoalsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };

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

    private async Task<(int CardId, int BamId)> OwnCardAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var me = await context.Users.SingleAsync(u => u.Username == ApiFactory.UserUsername);
        var card = await TestCards.AddAsync(context, me, 500m, last4: "7070");
        return (card.Id, card.CurrencyId);
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndAdminForbidden()
    {
        var anonymous = await ClientAsync(null, "Mobile");
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/savings-goals")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/savings-goals")).StatusCode);
    }

    [Fact]
    public async Task CreateDepositWithdrawDelete_Flow()
    {
        var client = await ClientAsync(ApiFactory.UserUsername, "Mobile");
        var (cardId, bamId) = await OwnCardAsync();

        var created = await client.PostAsJsonAsync("/savings-goals", new { name = "Bicikl", targetAmount = 300m, currencyId = bamId });
        var goal = (await created.Content.ReadFromJsonAsync<SavingsGoalResponse>(Json))!;
        var deposit = await client.PostAsJsonAsync($"/savings-goals/{goal.Id}/deposit", new { cardId, amount = 300m });
        var reached = (await deposit.Content.ReadFromJsonAsync<SavingsGoalResponse>(Json))!;
        var refused = await client.DeleteAsync($"/savings-goals/{goal.Id}");
        var withdraw = await client.PostAsJsonAsync($"/savings-goals/{goal.Id}/withdraw", new { cardId, amount = 300m });
        var deleted = await client.DeleteAsync($"/savings-goals/{goal.Id}");
        var gone = await client.GetAsync($"/savings-goals/{goal.Id}");

        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        Assert.Equal((100, true), (reached.Percent, reached.AchievedAt is not null));
        Assert.Equal(HttpStatusCode.BadRequest, refused.StatusCode);
        Assert.Equal(HttpStatusCode.OK, withdraw.StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, gone.StatusCode);
    }

    [Fact]
    public async Task InvalidRequest_ReturnsFieldErrors()
    {
        var client = await ClientAsync(ApiFactory.UserUsername, "Mobile");

        var response = await client.PostAsJsonAsync("/savings-goals", new { name = "", targetAmount = 0m, currencyId = 0 });
        var body = await response.Content.ReadAsStringAsync();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Contains("Naziv je obavezan.", body);
        Assert.Contains("Valuta je obavezna.", body);
    }
}
