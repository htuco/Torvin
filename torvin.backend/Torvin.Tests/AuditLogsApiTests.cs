using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.API.Middleware;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Services;

namespace Torvin.Tests;

[Collection(ApiCollection.Name)]
public class AuditLogsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private const string Url = "/admin/audit-logs";
    private const string AdminPhotoKey = "0123456789abcdef0123456789abcdef";

    // Zapisi transakcija iz tri dana, upisani direktno, da filteri imaju poznat skup. Blokiranje kartice u testu
    // correlation ID-a pravi zapise za karticu, pa ovi testovi filtriraju po transakcijama
    private static readonly DateTime First = new(2026, 11, 1, 10, 0, 0, DateTimeKind.Utc);

    public async Task InitializeAsync()
    {
        await factory.SeedUsersAsync();
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        if (await context.AuditLogs.AnyAsync(a => a.EntityType == nameof(Transaction)))
        {
            return;
        }

        var admin = await context.Users.SingleAsync(u => u.Username == ApiFactory.AdminUsername);
        var user = await context.Users.SingleAsync(u => u.Username == ApiFactory.UserUsername);
        admin.PhotoKey = AdminPhotoKey;
        context.AuditLogs.AddRange(
            Log(user.Id, 9001, First, "Prenos za stanarinu."),
            Log(admin.Id, 9002, First.AddDays(1), "Prenos poslije provjere."),
            Log(null, 9003, First.AddDays(2), "Sistemski zapis."));
        await context.SaveChangesAsync();
    }

    public Task DisposeAsync() => Task.CompletedTask;

    private static AuditLog Log(int? actorUserId, int entityId, DateTime createdAt, string description) => new()
    {
        ActorUserId = actorUserId,
        Action = AuditActions.TransactionCompleted,
        EntityType = nameof(Transaction),
        EntityId = entityId,
        OldValues = """{"FromCardBalance":"100.00","ToCardBalance":"0.00"}""",
        NewValues = """{"FromCardBalance":"90.00","ToCardBalance":"10.00"}""",
        Description = description,
        CreatedAt = createdAt,
    };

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

    private static async Task<List<int>> EntityIdsAsync(HttpClient client, string query)
    {
        var page = await client.GetFromJsonAsync<PagedResult<AuditLogResponse>>($"{Url}?entityType=Transaction&{query}");
        return page!.Items.Select(a => a.EntityId).ToList();
    }

    [Fact]
    public async Task Admin_GetsNewestFirst_WithActorName_AndSystemEntryWithoutActor()
    {
        var client = await AdminAsync();

        var page = await client.GetFromJsonAsync<PagedResult<AuditLogResponse>>($"{Url}?entityType=Transaction");

        Assert.Equal([9003, 9002, 9001], page!.Items.Select(a => a.EntityId));
        Assert.Equal(3, page.TotalCount);
        Assert.Null(page.Items[0].ActorUserId);
        Assert.Null(page.Items[0].ActorUserUsername);
        Assert.Equal(ApiFactory.AdminUsername, page.Items[1].ActorUserUsername);
        Assert.Equal([null, AdminPhotoKey, null], page.Items.Select(a => a.ActorUserPhotoKey));
        Assert.Equal("Prenos poslije provjere.", page.Items[1].Description);
        Assert.Equal("""{"FromCardBalance":"90.00","ToCardBalance":"10.00"}""", page.Items[1].NewValues);
    }

    [Fact]
    public async Task Filters_ByAction_Actor_Entity_Fts_AndPeriodWithExclusiveEnd()
    {
        var client = await AdminAsync();
        int adminId;
        using (var scope = factory.Services.CreateScope())
        {
            var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
            adminId = await context.Users.Where(u => u.Username == ApiFactory.AdminUsername).Select(u => u.Id).SingleAsync();
        }

        Assert.Equal([9003, 9002, 9001], await EntityIdsAsync(client, $"action={AuditActions.TransactionCompleted}"));
        Assert.Empty(await EntityIdsAsync(client, $"action={AuditActions.CardBlocked}"));
        Assert.Equal([9002], await EntityIdsAsync(client, $"actorUserId={adminId}"));
        Assert.Equal([9001], await EntityIdsAsync(client, "entityId=9001"));
        Assert.Equal([9001], await EntityIdsAsync(client, "fts=stanarinu"));
        Assert.Equal([9002], await EntityIdsAsync(client, $"fts={ApiFactory.AdminUsername}"));
        // Puno ime ("Ime Prezime"), kako ga admin upiše u pretragu
        Assert.Equal([9002], await EntityIdsAsync(client, $"fts=Test%20{ApiFactory.AdminUsername}"));
        // Lokalni dan 2. novembra (UTC+1): od ponoći uključivo do ponoći sljedećeg dana isključivo
        Assert.Equal([9002],
            await EntityIdsAsync(client, "dateFrom=2026-11-02T00:00:00%2B01:00&dateTo=2026-11-03T00:00:00%2B01:00"));
    }

    [Fact]
    public async Task User_IsForbidden_AndAnonymous_IsUnauthorized()
    {
        var user = await ClientAsync(ApiFactory.UserUsername, "Mobile");
        var anonymous = await ClientAsync(null, "Desktop");

        Assert.Equal(HttpStatusCode.Forbidden, (await user.GetAsync(Url)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync(Url)).StatusCode);
    }

    [Fact]
    public async Task InvalidPeriod_AndTooLargePage_AreFieldErrors()
    {
        var client = await AdminAsync();

        var period = await client.GetAsync($"{Url}?dateFrom=2026-11-03T00:00:00Z&dateTo=2026-11-02T00:00:00Z");
        var periodError = await period.Content.ReadFromJsonAsync<ErrorResponse>();
        var page = await client.GetAsync($"{Url}?pageSize=101");
        var pageError = await page.Content.ReadFromJsonAsync<ErrorResponse>();

        Assert.Equal(HttpStatusCode.BadRequest, period.StatusCode);
        Assert.Equal([TransactionService.DateRangeInvalid], periodError!.Errors!["dateTo"]);
        Assert.Equal(HttpStatusCode.BadRequest, page.StatusCode);
        Assert.Equal(["Veličina stranice mora biti između 1 i 100."], pageError!.Errors!["pageSize"]);
    }

    [Fact]
    public async Task CardBlock_IsRecorded_WithCorrelationIdOfTheRequest()
    {
        var user = await ClientAsync(ApiFactory.UserUsername, "Mobile");
        var admin = await AdminAsync();
        int cardId;
        using (var scope = factory.Services.CreateScope())
        {
            var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
            var owner = await context.Users.SingleAsync(u => u.Username == ApiFactory.UserUsername);
            cardId = (await TestCards.AddAsync(context, owner, 10m, CardStatusCodes.Active, last4: "1717")).Id;
        }

        using var request = new HttpRequestMessage(HttpMethod.Post, $"/cards/{cardId}/block");
        request.Headers.Add(CorrelationIdMiddleware.HeaderName, "test-17");
        var block = await user.SendAsync(request);
        var page = await admin.GetFromJsonAsync<PagedResult<AuditLogResponse>>(
            $"{Url}?entityType=Card&entityId={cardId}");

        Assert.Equal(HttpStatusCode.OK, block.StatusCode);
        var entry = Assert.Single(page!.Items);
        Assert.Equal(AuditActions.CardBlocked, entry.Action);
        Assert.Equal(ApiFactory.UserUsername, entry.ActorUserUsername);
        Assert.Equal("test-17", entry.CorrelationId);
        Assert.Equal("""{"Status":"Active"}""", entry.OldValues);
        Assert.Equal("""{"Status":"Blocked"}""", entry.NewValues);
    }
}
