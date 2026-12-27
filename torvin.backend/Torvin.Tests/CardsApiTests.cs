using System.Globalization;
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
using Torvin.Model.Validation;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

[Collection(ApiCollection.Name)]
public class CardsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private const string CardNumber = "5555555555554444";

    // API šalje enume kao tekst ("Mastercard"), pa ih klijent u testu čita isto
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

    private Task<HttpClient> AdminAsync() => ClientAsync(ApiFactory.AdminUsername, "Desktop");

    private Task<HttpClient> UserAsync() => ClientAsync(ApiFactory.UserUsername, "Mobile");

    private static string Expiry() => DateTime.UtcNow.AddYears(3).ToString("MM/yy", CultureInfo.InvariantCulture);

    // Kartica drugog korisnika, upisana direktno u bazu
    private async Task<int> AddForeignCardAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var other = await TestUsers.AddAsync(context, $"drugi.{Guid.NewGuid():N}", AppRoles.User);
        var card = new Card
        {
            UserId = other.Id, CardTypeId = 1, CurrencyId = 1,
            CardStatusId = await context.CardStatuses.Where(s => s.Code == CardStatusCodes.Active).Select(s => s.Id).SingleAsync(),
            Network = CardNetwork.Visa, Last4Digits = "7777", ExpiresAt = new DateOnly(2030, 12, 31), RowVersion = [1],
        };
        context.Cards.Add(card);
        await context.SaveChangesAsync();
        return card.Id;
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized()
    {
        var client = await ClientAsync(null, "Mobile");

        var response = await client.GetAsync("/cards");

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task EachRole_IsLimitedToItsOwnEndpoints()
    {
        var admin = await AdminAsync();
        var user = await UserAsync();

        var adminOnUserCards = await admin.GetAsync("/cards");
        var userOnAdminCards = await user.GetAsync("/admin/cards");
        var userChangesStatus = await user.PutAsJsonAsync("/admin/cards/1/status", new { cardStatusId = 3, reason = "Pokušaj korisnika." });

        Assert.Equal(HttpStatusCode.Forbidden, adminOnUserCards.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, userOnAdminCards.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, userChangesStatus.StatusCode);
    }

    [Fact]
    public async Task Create_Returns201WithoutFullNumber_AndCardIsFirstInList()
    {
        var client = await UserAsync();

        var create = await client.PostAsJsonAsync("/cards",
            new { cardTypeId = 1, currencyId = 1, name = "Online", cardNumber = CardNumber, expiry = Expiry() });
        var body = await create.Content.ReadAsStringAsync();
        var list = await client.GetFromJsonAsync<PagedResult<CardResponse>>("/cards", Json);

        Assert.Equal(HttpStatusCode.Created, create.StatusCode);
        Assert.DoesNotContain(CardNumber, body);
        Assert.DoesNotContain("cardNumber", body);
        Assert.Contains("\"network\":\"Mastercard\"", body);
        Assert.Equal("4444", list!.Items[0].Last4Digits);
        Assert.Equal(CardStatusCodes.Pending, list.Items[0].CardStatusCode);
    }

    [Theory]
    [InlineData("4111111111111112", "Broj kartice nije važeći. Provjerite cifre (npr. 4111111111111111).")]
    [InlineData("6011111111111117", "Podržane su samo Visa i Mastercard kartice.")]
    public async Task Create_WithInvalidNumber_GetsFieldError(string number, string message)
    {
        var client = await UserAsync();

        var response = await client.PostAsJsonAsync("/cards",
            new { cardTypeId = 1, currencyId = 1, cardNumber = number, expiry = Expiry() });
        var error = await response.Content.ReadFromJsonAsync<ErrorResponse>();

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal([message], error!.Errors!["cardNumber"]);
    }

    [Fact]
    public async Task ForeignCard_IsNotFound()
    {
        var client = await UserAsync();
        var foreignId = await AddForeignCardAsync();

        var get = await client.GetAsync($"/cards/{foreignId}");
        var block = await client.PostAsync($"/cards/{foreignId}/block", null);
        var error = await block.Content.ReadFromJsonAsync<ErrorResponse>();

        Assert.Equal(HttpStatusCode.NotFound, get.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, block.StatusCode);
        Assert.Equal(CardService.NotFound, error!.Message);
    }

    [Fact]
    public async Task PageSizeOver100_IsRejected()
    {
        var client = await AdminAsync();

        var response = await client.GetAsync("/admin/cards?pageSize=101");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Admin_ChangesStatusWithReason_AndWithoutReasonGetsFieldError()
    {
        var client = await AdminAsync();
        var cardId = await AddForeignCardAsync();

        var withoutReason = await client.PutAsJsonAsync($"/admin/cards/{cardId}/status", new { cardStatusId = 3 });
        var error = await withoutReason.Content.ReadFromJsonAsync<ErrorResponse>();
        var blocked = await client.PutAsJsonAsync($"/admin/cards/{cardId}/status",
            new { cardStatusId = 3, reason = "Sumnjiva aktivnost." });

        Assert.Equal(HttpStatusCode.BadRequest, withoutReason.StatusCode);
        Assert.Equal(["Razlog je obavezan."], error!.Errors!["reason"]);
        Assert.Equal(HttpStatusCode.OK, blocked.StatusCode);
        Assert.Equal(CardStatusCodes.Blocked, (await blocked.Content.ReadFromJsonAsync<CardResponse>(Json))!.CardStatusCode);
    }

    // Kartica prijavljenog korisnika u traženom statusu i s balansom, upisana direktno u bazu
    private async Task<int> AddUserCardAsync(string statusCode, decimal balance)
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var user = await context.Users.SingleAsync(u => u.Username == ApiFactory.UserUsername);
        return (await TestCards.AddAsync(context, user, balance, statusCode, last4: "5150")).Id;
    }

    [Fact]
    public async Task Cancel_PendingCard_OwnerGets200_AdminIsForbidden_AndAdminClosesThroughStatusEndpoint()
    {
        var user = await UserAsync();
        var admin = await AdminAsync();
        var ownerCancels = await AddUserCardAsync(CardStatusCodes.Pending, 0m);
        var adminCloses = await AddUserCardAsync(CardStatusCodes.Pending, 0m);
        int closedId;
        using (var scope = factory.Services.CreateScope())
        {
            closedId = await scope.ServiceProvider.GetRequiredService<TorvinDbContext>().CardStatuses
                .Where(s => s.Code == CardStatusCodes.Closed).Select(s => s.Id).SingleAsync();
        }

        var cancelled = await user.PostAsync($"/cards/{ownerCancels}/cancel", null);
        var adminOnUserRoute = await admin.PostAsync($"/cards/{adminCloses}/cancel", null);
        var closedByAdmin = await admin.PutAsJsonAsync($"/admin/cards/{adminCloses}/status",
            new { cardStatusId = closedId, reason = "Korisnik je tražio otkazivanje." });

        Assert.Equal(HttpStatusCode.OK, cancelled.StatusCode);
        Assert.Equal(CardStatusCodes.Closed, (await cancelled.Content.ReadFromJsonAsync<CardResponse>(Json))!.CardStatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, adminOnUserRoute.StatusCode);
        Assert.Equal(HttpStatusCode.OK, closedByAdmin.StatusCode);
        Assert.Equal(CardStatusCodes.Closed, (await closedByAdmin.Content.ReadFromJsonAsync<CardResponse>(Json))!.CardStatusCode);
    }

    [Fact]
    public async Task AdminCard_HasOwnersPhotoKey()
    {
        var cardId = await AddForeignCardAsync();
        var key = ProfilePhotoKey.New();
        using (var scope = factory.Services.CreateScope())
        {
            var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
            (await context.Cards.Include(c => c.User).SingleAsync(c => c.Id == cardId)).User.PhotoKey = key;
            await context.SaveChangesAsync();
        }

        var card = await (await AdminAsync()).GetFromJsonAsync<CardResponse>($"/admin/cards/{cardId}", Json);

        Assert.Equal(key, card!.UserPhotoKey);
    }

    [Fact]
    public async Task TopUp_Returns201ForAdmin_IsForbiddenForUser_AndInvalidRequestGetsFieldErrors()
    {
        var user = await UserAsync();
        var admin = await AdminAsync();
        var cardId = await AddUserCardAsync(CardStatusCodes.Active, 5m);
        var url = $"/admin/cards/{cardId}/top-up";

        var asUser = await user.PostAsJsonAsync(url, new { amount = 100m, reason = "Pokušaj korisnika." });
        var empty = await admin.PostAsJsonAsync(url, new { });
        var errors = (await empty.Content.ReadFromJsonAsync<ErrorResponse>())!.Errors!;
        var created = await admin.PostAsJsonAsync(url, new { amount = 100m, reason = "Uplata na šalteru" });
        var transaction = await created.Content.ReadFromJsonAsync<AdminTransactionResponse>(Json);
        var card = await admin.GetFromJsonAsync<CardResponse>($"/admin/cards/{cardId}", Json);

        Assert.Equal(HttpStatusCode.Forbidden, asUser.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, empty.StatusCode);
        Assert.Equal([Money.InvalidAmount], errors["amount"]);
        Assert.Equal(["Razlog je obavezan."], errors["reason"]);
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        Assert.Equal((100m, TransactionTypeCodes.TopUp), (transaction!.Amount, transaction.TransactionTypeCode));
        Assert.Equal(105m, card!.Balance);
    }

    [Fact]
    public async Task Movements_AreForOwnerOnly_AndPageSizeIsLimited()
    {
        var user = await UserAsync();
        var admin = await AdminAsync();
        var cardId = await AddUserCardAsync(CardStatusCodes.Active, 5m);

        var mine = await user.GetFromJsonAsync<PagedResult<CardMovementResponse>>($"/cards/{cardId}/movements", Json);
        var foreign = await user.GetAsync($"/cards/{await AddForeignCardAsync()}/movements");
        var asAdmin = await admin.GetAsync($"/cards/{cardId}/movements");
        var tooLarge = await user.GetAsync($"/cards/{cardId}/movements?pageSize=101");

        Assert.Empty(mine!.Items);
        Assert.Equal(HttpStatusCode.NotFound, foreign.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, asAdmin.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, tooLarge.StatusCode);
    }

    [Fact]
    public async Task MoveBalance_FromActiveCard_NeedsAmount_AndForeignCardIsNotFound()
    {
        var user = await UserAsync();
        var fromId = await AddUserCardAsync(CardStatusCodes.Active, 80m);
        var toId = await AddUserCardAsync(CardStatusCodes.Active, 0m);

        var withoutAmount = await user.PostAsJsonAsync($"/cards/{fromId}/move-balance", new { toCardId = toId });
        var tooPrecise = await user.PostAsJsonAsync($"/cards/{fromId}/move-balance", new { toCardId = toId, amount = 1.005m });
        var foreign = await user.PostAsJsonAsync($"/cards/{await AddForeignCardAsync()}/move-balance",
            new { toCardId = toId, amount = 10m });
        var moved = await user.PostAsJsonAsync($"/cards/{fromId}/move-balance", new { toCardId = toId, amount = 25.5m });

        Assert.Equal([Money.InvalidAmount], (await withoutAmount.Content.ReadFromJsonAsync<ErrorResponse>())!.Errors!["amount"]);
        Assert.Equal([Money.InvalidAmount], (await tooPrecise.Content.ReadFromJsonAsync<ErrorResponse>())!.Errors!["amount"]);
        Assert.Equal(HttpStatusCode.NotFound, foreign.StatusCode);
        Assert.Equal(HttpStatusCode.Created, moved.StatusCode);
        Assert.Equal(25.5m, (await moved.Content.ReadFromJsonAsync<TransactionResponse>(Json))!.Amount);
    }

    [Fact]
    public async Task MoveBalance_Returns201WithTransaction_ForAdminIsForbidden_AndMissingCardIsFieldError()
    {
        var user = await UserAsync();
        var admin = await AdminAsync();
        var lostId = await AddUserCardAsync(CardStatusCodes.Lost, 80m);
        var activeId = await AddUserCardAsync(CardStatusCodes.Active, 0m);

        var asAdmin = await admin.PostAsJsonAsync($"/cards/{lostId}/move-balance", new { toCardId = activeId });
        var withoutCard = await user.PostAsJsonAsync($"/cards/{lostId}/move-balance", new { toCardId = 0 });
        var error = await withoutCard.Content.ReadFromJsonAsync<ErrorResponse>();
        var moved = await user.PostAsJsonAsync($"/cards/{lostId}/move-balance", new { toCardId = activeId });
        var transaction = await moved.Content.ReadFromJsonAsync<TransactionResponse>(Json);

        Assert.Equal(HttpStatusCode.Forbidden, asAdmin.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, withoutCard.StatusCode);
        Assert.Equal(["Kartica je obavezna."], error!.Errors!["toCardId"]);
        Assert.Equal(HttpStatusCode.Created, moved.StatusCode);
        Assert.Equal(80m, transaction!.Amount);
        Assert.Equal(TransactionTypeCodes.OwnCardTransfer, transaction.TransactionTypeCode);
    }
}
