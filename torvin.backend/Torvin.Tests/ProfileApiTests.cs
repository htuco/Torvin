using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Profil kroz cijeli API: vlasnik iz tokena, nova lozinka poništava stare tokene, a slika se provjerava po sadržaju
[Collection(ApiCollection.Name)]
public class ProfileApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private const string NewPassword = "Nova.Lozinka.456";

    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private async Task<(int Id, string Username)> NewUserAsync()
    {
        var username = $"me.{Guid.NewGuid():N}"[..30];
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        return ((await TestUsers.AddAsync(context, username, AppRoles.User)).Id, username);
    }

    private static Task<HttpResponseMessage> LoginAsync(HttpClient client, string username, string password,
        string app = "Mobile") => client.PostAsJsonAsync("/auth/login", new { login = username, password, app });

    private static async Task<string> TokenAsync(HttpClient client, string username, string password = TestUsers.Password,
        string app = "Mobile")
    {
        var response = await LoginAsync(client, username, password, app);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
    }

    private static Task<HttpResponseMessage> SendAsync(HttpClient client, HttpMethod method, string path, string? token,
        HttpContent? content = null)
    {
        var request = new HttpRequestMessage(method, path) { Content = content };
        if (token is not null)
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }

        return client.SendAsync(request);
    }

    private static Task<HttpResponseMessage> ChangeAsync(HttpClient client, string token, string current, string next) =>
        SendAsync(client, HttpMethod.Put, "/me/password", token,
            JsonContent.Create(new { currentPassword = current, newPassword = next, confirmPassword = next }));

    private static MultipartFormDataContent Image(byte[] data, string contentType)
    {
        var file = new ByteArrayContent(data);
        file.Headers.ContentType = new MediaTypeHeaderValue(contentType);
        return new MultipartFormDataContent { { file, "image", "slika.png" } };
    }

    [Fact]
    public async Task Profile_IsReadAndUpdatedForTokenOwner_AndIgnoresForeignFields()
    {
        using var client = factory.CreateClient();
        var (_, username) = await NewUserAsync();
        var token = await TokenAsync(client, username);

        Assert.Equal(HttpStatusCode.Unauthorized, (await SendAsync(client, HttpMethod.Get, "/me", null)).StatusCode);

        var updated = await SendAsync(client, HttpMethod.Put, "/me", token, JsonContent.Create(new
        {
            firstName = " Amra ",
            lastName = "Hodžić",
            phoneNumber = "+387 61 111 222",
            email = "drugi@torvin.local",
        }));
        var profile = (await updated.Content.ReadFromJsonAsync<ProfileResponse>())!;

        Assert.Equal(("Amra", "+387 61 111 222", $"{username}@torvin.local"),
            (profile.FirstName, profile.PhoneNumber, profile.Email));
        Assert.Contains("Amra", (await AuditAsync(username, AuditActions.ProfileUpdated)).NewValues);

        // Druga izmjena mijenja samo prezime, pa ni ime ni telefon ne ulaze u trag
        await SendAsync(client, HttpMethod.Put, "/me", token,
            JsonContent.Create(new { firstName = "Amra", lastName = "Begić", phoneNumber = "+387 61 111 222" }));
        using (var scope = factory.Services.CreateScope())
        {
            var last = await scope.ServiceProvider.GetRequiredService<TorvinDbContext>().AuditLogs.AsNoTracking()
                .Where(a => a.ActorUser!.Username == username).OrderByDescending(a => a.Id).FirstAsync();
            Assert.Equal(["LastName"], JsonSerializer.Deserialize<Dictionary<string, string>>(last.NewValues!)!.Keys);
        }

        var invalid = await SendAsync(client, HttpMethod.Put, "/me", token,
            JsonContent.Create(new { firstName = "", lastName = "A", phoneNumber = "abc" }));
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);
    }

    private async Task<AuditLog> AuditAsync(string username, string action)
    {
        using var scope = factory.Services.CreateScope();
        return await scope.ServiceProvider.GetRequiredService<TorvinDbContext>().AuditLogs.AsNoTracking()
            .SingleAsync(a => a.Action == action && a.ActorUser!.Username == username);
    }

    [Fact]
    public async Task PasswordChange_RevokesOldTokens_ReturnsNewOne_AndRejectsReuse()
    {
        using var client = factory.CreateClient();
        var (_, username) = await NewUserAsync();
        var first = await TokenAsync(client, username);
        var second = await TokenAsync(client, username);

        var wrong = await ChangeAsync(client, first, "Pogresna.1", NewPassword);
        Assert.Equal(HttpStatusCode.BadRequest, wrong.StatusCode);
        Assert.Contains(AuthService.CurrentPasswordWrong,
            (await wrong.Content.ReadFromJsonAsync<ErrorResponse>())!.Errors!["currentPassword"]);
        Assert.Equal(HttpStatusCode.BadRequest,
            (await ChangeAsync(client, first, TestUsers.Password, TestUsers.Password)).StatusCode);

        var changed = await ChangeAsync(client, first, TestUsers.Password, NewPassword);
        Assert.Equal(HttpStatusCode.OK, changed.StatusCode);
        var fresh = (await changed.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
        // Jedan zapis za uspjelu promjenu, nijedan za odbijene, i bez ijedne vrijednosti
        var audit = await AuditAsync(username, AuditActions.PasswordChanged);
        Assert.Equal((null, null, null), (audit.OldValues, audit.NewValues, audit.Description));

        Assert.Equal(HttpStatusCode.Unauthorized, (await SendAsync(client, HttpMethod.Get, "/me", first)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await SendAsync(client, HttpMethod.Get, "/me", second)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await SendAsync(client, HttpMethod.Get, "/me", fresh)).StatusCode);
        Assert.Equal(HttpStatusCode.OK,
            (await SendAsync(client, HttpMethod.Get, "/me", await TokenAsync(client, username, NewPassword))).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest,
            (await ChangeAsync(client, fresh, NewPassword, TestUsers.Password)).StatusCode);
    }

    [Fact]
    public async Task PasswordChange_LocksAfterRepeatedWrongPassword()
    {
        using var client = factory.CreateClient();
        var (_, username) = await NewUserAsync();
        var token = await TokenAsync(client, username);

        for (var i = 0; i < AuthService.MaxFailedLogins; i++)
        {
            await ChangeAsync(client, token, "Pogresna.1", NewPassword);
        }

        var locked = await ChangeAsync(client, token, TestUsers.Password, NewPassword);
        Assert.Equal(AuthService.TooManyPasswordAttempts,
            (await locked.Content.ReadFromJsonAsync<ErrorResponse>())!.Message);
    }

    [Fact]
    public async Task Photo_IsValidatedByContent_ServedToOwnerAndAdmin_AndRemovable()
    {
        using var client = factory.CreateClient();
        var (id, username) = await NewUserAsync();
        var token = await TokenAsync(client, username);
        var admin = await TokenAsync(client, ApiFactory.AdminUsername, app: "Desktop");

        var fake = await SendAsync(client, HttpMethod.Put, "/me/photo", token, Image(TestImages.Text(), "image/png"));
        Assert.Equal(HttpStatusCode.BadRequest, fake.StatusCode);

        async Task<string?> UploadAsync() => (await (await SendAsync(client, HttpMethod.Put, "/me/photo", token,
            Image(TestImages.Png(), "image/png"))).Content.ReadFromJsonAsync<ProfileResponse>())!.PhotoKey;
        var first = await UploadAsync();
        var key = await UploadAsync();
        // Nova slika ima nov ključ, a stari više ne otvara ništa
        Assert.NotEqual(first, key);
        Assert.Equal(HttpStatusCode.NotFound, (await SendAsync(client, HttpMethod.Get, $"/photos/{first}", token)).StatusCode);

        var path = $"/photos/{key}";
        var mine = await SendAsync(client, HttpMethod.Get, path, token);
        Assert.Equal("image/png", mine.Content.Headers.ContentType?.MediaType);
        Assert.Equal(TestImages.Png(), await mine.Content.ReadAsByteArrayAsync());
        var detail = await SendAsync(client, HttpMethod.Get, $"/admin/users/{id}", admin);
        Assert.Equal(key, (await detail.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("user").GetProperty("photoKey").GetString());
        Assert.Equal(HttpStatusCode.OK, (await SendAsync(client, HttpMethod.Get, path, admin)).StatusCode);

        var removed = await SendAsync(client, HttpMethod.Delete, "/me/photo", token);
        Assert.Null((await removed.Content.ReadFromJsonAsync<ProfileResponse>())!.PhotoKey);
        // Brisanje slike koje nema ne ostavlja zapis: ukupno su tri, dva postavljanja i uklanjanje. Ključ ne ulazi u trag
        await SendAsync(client, HttpMethod.Delete, "/me/photo", token);
        using (var scope = factory.Services.CreateScope())
        {
            Assert.Equal(3, await scope.ServiceProvider.GetRequiredService<TorvinDbContext>().AuditLogs
                .CountAsync(a => a.Action == AuditActions.ProfileUpdated && a.ActorUserId == id && a.NewValues == null));
        }

        Assert.Equal(HttpStatusCode.NotFound, (await SendAsync(client, HttpMethod.Get, path, admin)).StatusCode);
    }
}
