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
using Torvin.Services.Database.Entities;

namespace Torvin.Tests;

// Rute, statusi i auth notifikacija kroz cijeli HTTP tok. Pravila su u NotificationServiceTests, a upis pročitanog
// (ExecuteUpdate, kojeg baza u memoriji nema) u NotificationReadSqlServerTests
[Collection(ApiCollection.Name)]
public class NotificationsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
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

    // Novi korisnik s jednom nepročitanom i jednom pročitanom notifikacijom, upisan direktno u bazu
    private async Task<(string Username, int UnreadId, int ReadId)> UserWithNotificationsAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var user = await TestUsers.AddAsync(context, $"nt.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var unread = new Notification
        {
            UserId = user.Id,
            Type = NotificationType.TransactionReceived,
            Title = "Primljen novac",
            Message = "Tekst",
        };
        var read = new Notification
        {
            UserId = user.Id,
            Type = NotificationType.CardBlocked,
            Title = "Kartica blokirana",
            Message = "Tekst",
            IsRead = true,
            ReadAt = DateTime.UtcNow.AddDays(-1),
        };
        context.Notifications.AddRange(unread, read);
        await context.SaveChangesAsync();
        return (user.Username, unread.Id, read.Id);
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndAdmin_GetsForbidden()
    {
        var anonymous = await ClientAsync(null);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/notifications")).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/notifications/unread-count")).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.PostAsync("/notifications/read-all", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/notifications")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.PostAsync("/notifications/1/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.PostAsync("/notifications/read-all", null)).StatusCode);
    }

    [Fact]
    public async Task ListCountAndRead_WorkForOwner()
    {
        var (username, unreadId, readId) = await UserWithNotificationsAsync();
        var client = await ClientAsync(username);

        var all = await client.GetFromJsonAsync<PagedResult<NotificationResponse>>("/notifications", Json);
        Assert.Equal(2, all!.TotalCount);
        var unread = await client.GetFromJsonAsync<PagedResult<NotificationResponse>>("/notifications?unreadOnly=true", Json);
        Assert.Equal([unreadId], unread!.Items.Select(n => n.Id));
        Assert.Equal(1, (await client.GetFromJsonAsync<UnreadCountResponse>("/notifications/unread-count", Json))!.Count);

        // Već pročitana ne ide u upis, pa ruta radi i nad bazom u memoriji. Upis nepročitane je u NotificationReadSqlServerTests
        var read = await client.PostAsync($"/notifications/{readId}/read", null);
        Assert.Equal(HttpStatusCode.OK, read.StatusCode);
        Assert.True((await read.Content.ReadFromJsonAsync<NotificationResponse>(Json))!.IsRead);
    }

    [Fact]
    public async Task ReadOthersNotification_IsNotFound()
    {
        var (_, othersNotificationId, _) = await UserWithNotificationsAsync();
        var (username, _, _) = await UserWithNotificationsAsync();
        var client = await ClientAsync(username);

        var response = await client.PostAsync($"/notifications/{othersNotificationId}/read", null);

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }
}
