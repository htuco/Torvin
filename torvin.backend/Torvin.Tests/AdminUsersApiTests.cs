using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.API.Infrastructure;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Cijeli API: blokiran korisnik gubi pristup sa starim tokenom na sljedećem zahtjevu, a admin endpointi traže rolu
// admina. Samo blokiranje (uslovni upis) je na SQL Serveru (AdminUsersSqlServerTests), jer ga baza u memoriji nema,
// pa ga ovdje zamjenjuje isti par koraka: račun postaje neaktivan i provjera tokena zaboravlja zapamćen odgovor
[Collection(ApiCollection.Name)]
public class AdminUsersApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private static readonly string[] AdminPaths =
        ["/admin/users", "/admin/dashboard", "/admin/transactions", "/admin/money-requests", "/admin/cards/1"];

    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<HttpResponseMessage> LoginAsync(HttpClient client, string username, string app) =>
        await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });

    private async Task<string> TokenAsync(HttpClient client, string username, string app)
    {
        var response = await LoginAsync(client, username, app);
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

    private async Task SetActiveAsync(string username, bool isActive)
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var user = await context.Users.SingleAsync(u => u.Username == username);
        user.IsActive = isActive;
        await context.SaveChangesAsync();
        scope.ServiceProvider.GetRequiredService<IActiveUserCheck>().Forget(user.Id);
    }

    [Fact]
    public async Task BlockedUser_OldTokenGets401_LoginGets403_AndActivationRestoresAccess()
    {
        var username = $"api.blk.{Guid.NewGuid():N}"[..30];
        using (var scope = factory.Services.CreateScope())
        {
            await TestUsers.AddAsync(scope.ServiceProvider.GetRequiredService<TorvinDbContext>(), username, AppRoles.User);
        }

        using var client = factory.CreateClient();
        var token = await TokenAsync(client, username, "Mobile");
        Assert.Equal(HttpStatusCode.OK, (await client.SendAsync(Get("/test/me", token))).StatusCode);

        await SetActiveAsync(username, false);

        var response = await client.SendAsync(Get("/test/me", token));
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
        Assert.Equal(JwtAuthenticationExtensions.UnauthorizedMessage,
            (await response.Content.ReadFromJsonAsync<ErrorResponse>())!.Message);

        var login = await LoginAsync(client, username, "Mobile");
        Assert.Equal(HttpStatusCode.Forbidden, login.StatusCode);
        Assert.Equal(AuthService.AccountBlocked, (await login.Content.ReadFromJsonAsync<ErrorResponse>())!.Message);

        await SetActiveAsync(username, true);
        Assert.Equal(HttpStatusCode.OK, (await client.SendAsync(Get("/test/me", token))).StatusCode);
    }

    [Fact]
    public async Task AdminEndpoints_RejectUserRoleAndAnonymous()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.UserUsername, "Mobile");

        foreach (var path in AdminPaths)
        {
            Assert.Equal(HttpStatusCode.Forbidden, (await client.SendAsync(Get(path, token))).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await client.SendAsync(Get(path, null))).StatusCode);
        }
    }

    [Fact]
    public async Task AdminLists_LimitPageSize_AndListOnlyUsers()
    {
        using var client = factory.CreateClient();
        var token = await TokenAsync(client, ApiFactory.AdminUsername, "Desktop");

        var tooBig = await client.SendAsync(Get("/admin/users?pageSize=101", token));
        Assert.Equal(HttpStatusCode.BadRequest, tooBig.StatusCode);

        var users = await client.SendAsync(Get($"/admin/users?fts={ApiFactory.AdminUsername}", token));
        Assert.Equal(HttpStatusCode.OK, users.StatusCode);
        Assert.Empty((await users.Content.ReadFromJsonAsync<PagedResult<UserResponse>>())!.Items);

        var range = await client.SendAsync(Get("/admin/dashboard?range=Sedmica", token));
        Assert.Equal(HttpStatusCode.BadRequest, range.StatusCode);
    }

    [Fact]
    public async Task Login_SetsLastLoginAt_OnlyWhenItSucceeds()
    {
        var username = $"api.lla.{Guid.NewGuid():N}"[..30];
        using (var scope = factory.Services.CreateScope())
        {
            await TestUsers.AddAsync(scope.ServiceProvider.GetRequiredService<TorvinDbContext>(), username, AppRoles.User);
        }

        using var client = factory.CreateClient();
        Assert.False((await client.PostAsJsonAsync("/auth/login",
            new { login = username, password = "Pogresna.123", app = "Mobile" })).IsSuccessStatusCode);
        Assert.False((await LoginAsync(client, username, "Desktop")).IsSuccessStatusCode);
        Assert.Null(await LastLoginAsync(username));

        var started = DateTime.UtcNow;
        await TokenAsync(client, username, "Mobile");
        Assert.True(await LastLoginAsync(username) >= started);
    }

    private async Task<DateTime?> LastLoginAsync(string username)
    {
        using var scope = factory.Services.CreateScope();
        return await scope.ServiceProvider.GetRequiredService<TorvinDbContext>().Users.AsNoTracking()
            .Where(u => u.Username == username).Select(u => u.LastLoginAt).SingleAsync();
    }
}
