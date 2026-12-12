using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Rute, statusi i auth zahtjeva za novac kroz cijeli HTTP tok. Pravila su u MoneyRequestServiceTests i
// MoneyRequestPaymentTests. Baza je zajednička za klasu, pa svaki test pravi svog platioca
[Collection(ApiCollection.Name)]
public class MoneyRequestsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    // API šalje enume kao tekst ("Pending"), pa ih klijent u testu čita isto
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };

    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpClient> ClientAsync(string? username, string app = "Mobile")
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

    // Korisnik s aktivnom BAM karticom, upisan direktno u bazu. Bez imena to je testni korisnik iz ApiFactory
    private async Task<(string Username, int UserId, int CardId, int CurrencyId)> UserWithCardAsync(decimal balance,
        string? username = null)
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var user = username is null
            ? await TestUsers.AddAsync(context, $"mr.{Guid.NewGuid():N}"[..30], AppRoles.User)
            : await context.Users.SingleAsync(u => u.Username == username);
        var card = await TestCards.AddAsync(context, user, balance, isDefault: username is null, last4: "2222");
        return (user.Username, user.Id, card.Id, card.CurrencyId);
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndAdmin_GetsForbidden()
    {
        var anonymous = await ClientAsync(null);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/money-requests")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/money-requests")).StatusCode);
    }

    [Fact]
    public async Task CreateAcceptPay_ReturnsCreatedAndPaidRequest()
    {
        var (_, _, _, currencyId) = await UserWithCardAsync(0m, ApiFactory.UserUsername);
        var payer = await UserWithCardAsync(100m);
        var requesterClient = await ClientAsync(ApiFactory.UserUsername);
        var payerClient = await ClientAsync(payer.Username);

        var create = await requesterClient.PostAsJsonAsync("/money-requests",
            new { payerUserId = payer.UserId, amount = 25.5m, currencyId, note = "Kafa" });
        Assert.Equal(HttpStatusCode.Created, create.StatusCode);
        var created = (await create.Content.ReadFromJsonAsync<MoneyRequestResponse>(Json))!;
        Assert.Equal(MoneyRequestStatus.Pending, created.Status);

        var received = await payerClient.GetFromJsonAsync<PagedResult<MoneyRequestResponse>>(
            "/money-requests?direction=Received&status=Pending", Json);
        Assert.Equal(created.Id, Assert.Single(received!.Items).Id);

        var accept = await payerClient.PostAsync($"/money-requests/{created.Id}/accept", null);
        Assert.Equal(HttpStatusCode.OK, accept.StatusCode);
        Assert.Equal(MoneyRequestStatus.Accepted, (await accept.Content.ReadFromJsonAsync<MoneyRequestResponse>(Json))!.Status);

        var pay = await payerClient.PostAsJsonAsync($"/money-requests/{created.Id}/pay", new { fromCardId = payer.CardId });
        Assert.Equal(HttpStatusCode.Created, pay.StatusCode);
        var transaction = (await pay.Content.ReadFromJsonAsync<TransactionResponse>(Json))!;
        Assert.Equal(TransactionTypeCodes.MoneyRequest, transaction.TransactionTypeCode);

        var paid = await requesterClient.GetFromJsonAsync<MoneyRequestResponse>($"/money-requests/{created.Id}", Json);
        Assert.Equal(MoneyRequestStatus.Paid, paid!.Status);
        Assert.Equal(transaction.Id, paid.TransactionId);
        Assert.Equal(TransactionDirection.Sent, paid.Direction);
    }

    [Fact]
    public async Task Reject_WithoutReason_IsBadRequest_WithFieldMessage()
    {
        var (_, _, _, currencyId) = await UserWithCardAsync(0m, ApiFactory.UserUsername);
        var payer = await UserWithCardAsync(100m);
        var requesterClient = await ClientAsync(ApiFactory.UserUsername);
        var payerClient = await ClientAsync(payer.Username);
        var create = await requesterClient.PostAsJsonAsync("/money-requests",
            new { payerUserId = payer.UserId, amount = 10m, currencyId });
        var created = (await create.Content.ReadFromJsonAsync<MoneyRequestResponse>(Json))!;

        var reject = await payerClient.PostAsJsonAsync($"/money-requests/{created.Id}/reject", new { });

        Assert.Equal(HttpStatusCode.BadRequest, reject.StatusCode);
        var error = await reject.Content.ReadFromJsonAsync<ErrorResponse>();
        Assert.Equal(["Razlog je obavezan."], error!.Errors!["reason"]);
    }

    [Fact]
    public async Task OthersRequest_IsNotFound_AndWrongSide_IsBadRequest()
    {
        var (_, _, _, currencyId) = await UserWithCardAsync(0m, ApiFactory.UserUsername);
        var payer = await UserWithCardAsync(100m);
        var stranger = await UserWithCardAsync(100m);
        var requesterClient = await ClientAsync(ApiFactory.UserUsername);
        var strangerClient = await ClientAsync(stranger.Username);
        var create = await requesterClient.PostAsJsonAsync("/money-requests",
            new { payerUserId = payer.UserId, amount = 10m, currencyId });
        var created = (await create.Content.ReadFromJsonAsync<MoneyRequestResponse>(Json))!;

        var strangerGet = await strangerClient.GetAsync($"/money-requests/{created.Id}");
        var requesterAccepts = await requesterClient.PostAsync($"/money-requests/{created.Id}/accept", null);

        Assert.Equal(HttpStatusCode.NotFound, strangerGet.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, requesterAccepts.StatusCode);
        Assert.Equal(MoneyRequestStateMachine.OnlyPayerResponds,
            (await requesterAccepts.Content.ReadFromJsonAsync<ErrorResponse>())!.Message);
    }
}
