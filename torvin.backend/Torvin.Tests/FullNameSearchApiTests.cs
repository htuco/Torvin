using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;

namespace Torvin.Tests;

// Lista prikazuje "Ime Prezime", pa pretraga mora naći baš taj tekst, a ne samo ime ili samo prezime
[Collection(ApiCollection.Name)]
public class FullNameSearchApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private readonly string _owner = $"vlasnik.{Guid.NewGuid():N}"[..20];
    private readonly string _other = $"druga.{Guid.NewGuid():N}"[..20];

    public async Task InitializeAsync()
    {
        await factory.SeedUsersAsync();
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var owner = await TestUsers.AddAsync(context, _owner, AppRoles.User);
        var other = await TestUsers.AddAsync(context, _other, AppRoles.User);
        var ownCard = await TestCards.AddAsync(context, owner, 100m, isDefault: true);
        var otherCard = await TestCards.AddAsync(context, other, 100m, isDefault: true);
        var transaction = await TestTransactions.AddAsync(context, ownCard, otherCard, 10m);
        context.ReversalRequests.Add(new ReversalRequest { TransactionId = transaction.Id, RequestedByUserId = owner.Id, Reason = "Greška." });
        context.FavoriteRecipients.Add(new FavoriteRecipient { UserId = owner.Id, RecipientUserId = other.Id });
        context.MoneyRequests.Add(new MoneyRequest { RequesterUserId = owner.Id, PayerUserId = other.Id, Amount = 5m, CurrencyId = ownCard.CurrencyId });
        await context.SaveChangesAsync();
    }

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpClient> ClientAsync(string username, string app)
    {
        var client = factory.CreateClient();
        var login = await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });
        login.EnsureSuccessStatusCode();
        var token = (await login.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    private static async Task<int> CountAsync(HttpClient client, string url, string fullName)
    {
        var page = await client.GetFromJsonAsync<JsonElement>($"{url}?fts={Uri.EscapeDataString(fullName)}");
        return page.GetProperty("totalCount").GetInt32();
    }

    [Theory]
    [InlineData("/transactions")]
    [InlineData("/money-requests")]
    [InlineData("/favorite-recipients")]
    public async Task UserLists_FindOtherPersonByFullName(string url)
    {
        var client = await ClientAsync(_owner, "Mobile");

        Assert.Equal(1, await CountAsync(client, url, $"Test {_other}"));
        Assert.Equal(0, await CountAsync(client, url, $"Test {_owner}"));
    }

    [Theory]
    [InlineData("/admin/users")]
    [InlineData("/admin/reversal-requests")]
    public async Task AdminLists_FindPersonByFullName(string url)
    {
        var client = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(1, await CountAsync(client, url, $"Test {_owner}"));
    }
}
