using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.API.Middleware;
using Torvin.Model.Constants;
using Torvin.Model.Messages;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Cijeli API: ko smije upravljati administratorima i šta se može s privremenom lozinkom
[Collection(ApiCollection.Name)]
public class SystemAdministratorsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private const string Path = "/system/administrators";
    private const string NewPassword = "Nova.lozinka1";

    private readonly string _systemAdmin = $"sys.{Guid.NewGuid():N}"[..30];

    public async Task InitializeAsync()
    {
        await factory.SeedUsersAsync();
        using var scope = factory.Services.CreateScope();
        await TestUsers.AddAsync(scope.ServiceProvider.GetRequiredService<TorvinDbContext>(), _systemAdmin, AppRoles.SystemAdmin);
    }

    public Task DisposeAsync() => Task.CompletedTask;

    private static async Task<HttpResponseMessage> SendAsync(HttpClient client, HttpMethod method, string path, string? token,
        object? body = null)
    {
        var request = new HttpRequestMessage(method, path);
        if (token is not null)
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }

        if (body is not null)
        {
            request.Content = JsonContent.Create(body);
        }

        return await client.SendAsync(request);
    }

    private static async Task<LoginResponse> LoginAsync(HttpClient client, string username, string app = "Desktop",
        string password = TestUsers.Password)
    {
        var response = await client.PostAsJsonAsync("/auth/login", new { login = username, password, app });
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<LoginResponse>())!;
    }

    private static object NewAdministrator(string username, string? email = null) =>
        new { firstName = "Ana", lastName = "Anić", username, email = email ?? $"{username}@torvin.local" };

    private static string Username() => $"adm.{Guid.NewGuid():N}"[..30];

    [Fact]
    public async Task OnlySystemAdministrator_ManagesAdministrators()
    {
        using var client = factory.CreateClient();
        var admin = (await LoginAsync(client, ApiFactory.AdminUsername)).Token;
        var user = (await LoginAsync(client, ApiFactory.UserUsername, "Mobile")).Token;

        foreach (var (method, path) in new[]
        {
            (HttpMethod.Get, Path), (HttpMethod.Post, Path), (HttpMethod.Post, $"{Path}/1/password"),
            (HttpMethod.Post, $"{Path}/1/deactivate"), (HttpMethod.Post, $"{Path}/1/activate"),
        })
        {
            var body = method == HttpMethod.Post ? NewAdministrator(Username()) : null;
            Assert.Equal(HttpStatusCode.Forbidden, (await SendAsync(client, method, path, admin, body)).StatusCode);
            Assert.Equal(HttpStatusCode.Forbidden, (await SendAsync(client, method, path, user, body)).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await SendAsync(client, method, path, null, body)).StatusCode);
        }
    }

    [Fact]
    public async Task SystemAdministrator_PassesAdminRoutes_AndMobileRejectsHim()
    {
        using var client = factory.CreateClient();
        var token = (await LoginAsync(client, _systemAdmin)).Token;

        foreach (var path in new[]
        {
            "/admin/users", "/admin/transactions", "/admin/money-requests", "/admin/standing-orders", "/admin/news",
            "/admin/audit-logs", "/admin/reversal-requests", "/admin/anomalies", "/admin/cards", Path,
        })
        {
            var response = await SendAsync(client, HttpMethod.Get, path, token);
            Assert.True(response.StatusCode == HttpStatusCode.OK, $"{path}: {response.StatusCode}");
        }

        var category = await SendAsync(client, HttpMethod.Post, "/transaction-categories", token,
            new { name = $"Kategorija {Guid.NewGuid():N}"[..30] });
        Assert.Equal(HttpStatusCode.Created, category.StatusCode);

        var mobile = await client.PostAsJsonAsync("/auth/login",
            new { login = _systemAdmin, password = TestUsers.Password, app = "Mobile" });
        Assert.Equal(HttpStatusCode.Forbidden, mobile.StatusCode);
    }

    [Fact]
    public async Task NewAdministrator_MustReplaceTemporaryPassword_BeforeAnythingElse()
    {
        using var client = factory.CreateClient();
        var system = (await LoginAsync(client, _systemAdmin)).Token;
        var username = Username();

        var created = await SendAsync(client, HttpMethod.Post, Path, system, NewAdministrator(username.ToUpperInvariant()));
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var response = (await created.Content.ReadFromJsonAsync<AdministratorPasswordResponse>())!;
        Assert.Equal(username, response.Administrator.Username);
        Assert.True(response.Administrator.MustChangePassword);

        var login = await LoginAsync(client, username, password: response.TemporaryPassword);
        Assert.True(login.MustChangePassword);
        foreach (var path in new[] { "/admin/users", "/me", "/news" })
        {
            var blocked = await SendAsync(client, HttpMethod.Get, path, login.Token);
            Assert.Equal(HttpStatusCode.Forbidden, blocked.StatusCode);
            Assert.Equal(PasswordChangeMiddleware.PasswordChangeRequired,
                (await blocked.Content.ReadFromJsonAsync<ErrorResponse>())!.Message);
        }

        var changed = await SendAsync(client, HttpMethod.Put, "/me/password", login.Token,
            new { currentPassword = response.TemporaryPassword, newPassword = NewPassword, confirmPassword = NewPassword });
        Assert.Equal(HttpStatusCode.OK, changed.StatusCode);
        var session = (await changed.Content.ReadFromJsonAsync<LoginResponse>())!;
        Assert.False(session.MustChangePassword);
        Assert.Equal(HttpStatusCode.OK, (await SendAsync(client, HttpMethod.Get, "/admin/users", session.Token)).StatusCode);
        Assert.False((await LoginAsync(client, username, password: NewPassword)).MustChangePassword);
    }

    [Fact]
    public async Task TemporaryPassword_AllowsLogout_AndIsOnlyInTheResponse()
    {
        using var client = factory.CreateClient();
        var system = (await LoginAsync(client, _systemAdmin)).Token;
        var username = Username();
        var created = await SendAsync(client, HttpMethod.Post, Path, system, NewAdministrator(username));
        var response = (await created.Content.ReadFromJsonAsync<AdministratorPasswordResponse>())!;

        var token = (await LoginAsync(client, username, password: response.TemporaryPassword)).Token;
        Assert.Equal(HttpStatusCode.NoContent, (await SendAsync(client, HttpMethod.Post, "/auth/logout", token)).StatusCode);

        var list = await SendAsync(client, HttpMethod.Get, $"{Path}?fts={username}", system);
        Assert.DoesNotContain(response.TemporaryPassword, await list.Content.ReadAsStringAsync());
        var email = factory.Publisher.Published.Select(p => p.Message).OfType<EmailRequested>()
            .Single(m => m.To == response.Administrator.Email);
        Assert.Contains(username, email.Body);
        Assert.DoesNotContain(response.TemporaryPassword, email.Body);

        using var scope = factory.Services.CreateScope();
        var audit = await scope.ServiceProvider.GetRequiredService<TorvinDbContext>().AuditLogs.SingleAsync(a =>
            a.Action == AuditActions.AdministratorCreated && a.EntityId == response.Administrator.Id);
        Assert.DoesNotContain(response.TemporaryPassword, $"{audit.NewValues} {audit.Description}");
    }

    [Fact]
    public async Task TakenUsernameAndEmail_AreBothReportedOnTheirFields()
    {
        using var client = factory.CreateClient();
        var system = (await LoginAsync(client, _systemAdmin)).Token;

        var response = await SendAsync(client, HttpMethod.Post, Path, system,
            NewAdministrator(ApiFactory.UserUsername, $"{ApiFactory.UserUsername}@torvin.local"));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var errors = (await response.Content.ReadFromJsonAsync<ErrorResponse>())!.Errors!;
        Assert.Equal(AuthService.UsernameTaken, Assert.Single(errors["username"]));
        Assert.Equal(AuthService.EmailTaken, Assert.Single(errors["email"]));
    }
}
