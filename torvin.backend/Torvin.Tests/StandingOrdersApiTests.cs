using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.StandingOrders;

namespace Torvin.Tests;

// Rute, statusi i auth trajnih naloga kroz cijeli HTTP tok. Pravila su u StandingOrderServiceTests. Baza je zajednička
// za klasu, pa svaki test pravi svoje korisnike
[Collection(ApiCollection.Name)]
public class StandingOrdersApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    // API šalje enume kao tekst ("Active"), pa ih klijent u testu čita isto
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

    // Novi korisnik s aktivnom BAM karticom, upisan direktno u bazu
    private async Task<(string Username, int UserId, int CardId)> UserWithCardAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var user = await TestUsers.AddAsync(context, $"so.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var card = await TestCards.AddAsync(context, user, 100m, isDefault: true, last4: "5555");
        return (user.Username, user.Id, card.Id);
    }

    private static object Body(int cardId, int recipientUserId, string frequency = "Monthly", decimal amount = 30m) => new
    {
        sourceCardId = cardId,
        recipientUserId,
        amount,
        frequency,
        startDate = NextRunCalculator.LocalDate(DateTime.UtcNow).AddDays(2).ToString("yyyy-MM-dd"),
        note = "Kirija",
    };

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndWrongRole_GetsForbidden()
    {
        var anonymous = await ClientAsync(null);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");
        var owner = await UserWithCardAsync();
        var user = await ClientAsync(owner.Username);

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/standing-orders")).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/admin/standing-orders")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/standing-orders")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await user.GetAsync("/admin/standing-orders")).StatusCode);
    }

    [Fact]
    public async Task CreatePauseResumeCancel_ReturnsOrderInEachStatus()
    {
        var owner = await UserWithCardAsync();
        var recipient = await UserWithCardAsync();
        var client = await ClientAsync(owner.Username);

        var create = await client.PostAsJsonAsync("/standing-orders", Body(owner.CardId, recipient.UserId));
        Assert.Equal(HttpStatusCode.Created, create.StatusCode);
        var created = (await create.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!;
        Assert.Equal(StandingOrderStatus.Active, created.Status);
        Assert.NotNull(created.NextExecutionAt);

        var paused = await client.PostAsync($"/standing-orders/{created.Id}/pause", null);
        Assert.Equal(StandingOrderStatus.Paused, (await paused.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!.Status);

        var resumed = await client.PostAsync($"/standing-orders/{created.Id}/resume", null);
        Assert.Equal(StandingOrderStatus.Active, (await resumed.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!.Status);

        var cancelled = await client.PostAsync($"/standing-orders/{created.Id}/cancel", null);
        Assert.Equal(StandingOrderStatus.Cancelled, (await cancelled.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!.Status);

        var list = await client.GetFromJsonAsync<PagedResult<StandingOrderResponse>>("/standing-orders?status=Cancelled", Json);
        Assert.Equal(created.Id, Assert.Single(list!.Items).Id);
    }

    [Fact]
    public async Task Update_ChangesAmount()
    {
        var owner = await UserWithCardAsync();
        var recipient = await UserWithCardAsync();
        var client = await ClientAsync(owner.Username);
        var create = await client.PostAsJsonAsync("/standing-orders", Body(owner.CardId, recipient.UserId));
        var created = (await create.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!;

        var update = await client.PutAsJsonAsync($"/standing-orders/{created.Id}", new
        {
            sourceCardId = owner.CardId,
            amount = 45m,
            frequency = "Weekly",
            startDate = created.StartDate.ToString("yyyy-MM-dd"),
        });

        Assert.Equal(HttpStatusCode.OK, update.StatusCode);
        var updated = (await update.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!;
        Assert.Equal(45m, updated.Amount);
        Assert.Equal(StandingOrderFrequency.Weekly, updated.Frequency);
    }

    [Fact]
    public async Task InvalidBody_IsBadRequest_WithFieldMessage()
    {
        var owner = await UserWithCardAsync();
        var recipient = await UserWithCardAsync();
        var client = await ClientAsync(owner.Username);

        var response = await client.PostAsJsonAsync("/standing-orders", Body(owner.CardId, recipient.UserId, frequency: "Yearly"));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var self = await client.PostAsJsonAsync("/standing-orders", Body(owner.CardId, owner.UserId));
        var error = await self.Content.ReadFromJsonAsync<ErrorResponse>();
        Assert.Equal(HttpStatusCode.BadRequest, self.StatusCode);
        Assert.Equal([Torvin.Services.Services.StandingOrderService.CannotPaySelf], error!.Errors!["recipientUserId"]);
    }

    [Theory]
    [InlineData("/standing-orders?pageSize=101")]
    [InlineData("/standing-orders?status=Nesto")]
    [InlineData("/standing-orders?frequency=Yearly")]
    [InlineData("/standing-orders/1/executions?status=Nesto")]
    [InlineData("/savings-goals/1/movements?type=Nesto")]
    public async Task InvalidQuery_IsBadRequest(string url)
    {
        var owner = await UserWithCardAsync();
        var client = await ClientAsync(owner.Username);

        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync(url)).StatusCode);
    }

    [Fact]
    public async Task OthersOrder_IsNotFound_AndAdminSeesIt()
    {
        var owner = await UserWithCardAsync();
        var recipient = await UserWithCardAsync();
        var stranger = await UserWithCardAsync();
        var ownerClient = await ClientAsync(owner.Username);
        var strangerClient = await ClientAsync(stranger.Username);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");
        var create = await ownerClient.PostAsJsonAsync("/standing-orders", Body(owner.CardId, recipient.UserId));
        var created = (await create.Content.ReadFromJsonAsync<StandingOrderResponse>(Json))!;

        Assert.Equal(HttpStatusCode.NotFound, (await strangerClient.GetAsync($"/standing-orders/{created.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await strangerClient.PostAsync($"/standing-orders/{created.Id}/cancel", null)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound,
            (await strangerClient.GetAsync($"/standing-orders/{created.Id}/executions")).StatusCode);

        var adminList = await admin.GetFromJsonAsync<PagedResult<StandingOrderResponse>>(
            $"/admin/standing-orders?userId={owner.UserId}", Json);
        Assert.Equal(created.Id, Assert.Single(adminList!.Items).Id);
        var executions = await admin.GetFromJsonAsync<PagedResult<StandingOrderExecutionResponse>>(
            $"/admin/standing-orders/{created.Id}/executions", Json);
        Assert.Empty(executions!.Items);
    }
}
