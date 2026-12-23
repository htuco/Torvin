using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;

namespace Torvin.Tests;

// Admin pregled anomalija kroz HTTP: samo admin, podrazumijevano samo označene, filter po skoru
[Collection(ApiCollection.Name)]
public class AnomaliesApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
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

    // Dvije ocijenjene transakcije: jedna anomalija (0,80) i jedna obična (0,10)
    private async Task<(int Flagged, int Usual)> AddAnomaliesAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var sender = await TestUsers.AddAsync(context, $"anom.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var receiver = await TestUsers.AddAsync(context, $"anom.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var from = await TestCards.AddAsync(context, sender, 5000m, last4: "7171");
        var to = await TestCards.AddAsync(context, receiver, 0m, last4: "7272");
        var flagged = await TestTransactions.AddAsync(context, from, to, 2500m);
        var usual = await TestTransactions.AddAsync(context, from, to, 50m);
        context.TransactionAnomalies.AddRange(
            new TransactionAnomaly { TransactionId = flagged.Id, Score = 0.80m, AmountScore = 0.40m, TimeScore = 0.15m,
                RecipientScore = 0.25m, IsAnomaly = true },
            new TransactionAnomaly { TransactionId = usual.Id, Score = 0.10m, AmountScore = 0.10m, IsAnomaly = false });
        await context.SaveChangesAsync();
        return (flagged.Id, usual.Id);
    }

    [Fact]
    public async Task OnlyAdmin_SeesAnomalies()
    {
        var anonymous = await ClientAsync(null, "Mobile");
        var user = await ClientAsync(ApiFactory.UserUsername, "Mobile");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/admin/anomalies")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await user.GetAsync("/admin/anomalies")).StatusCode);
    }

    [Fact]
    public async Task List_DefaultsToFlagged_AndFiltersByScore()
    {
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");
        var (flagged, usual) = await AddAnomaliesAsync();

        var onlyFlagged = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>("/admin/anomalies?pageSize=100");
        var all = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>("/admin/anomalies?isAnomaly=false&pageSize=100");
        var high = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>(
            "/admin/anomalies?isAnomaly=false&minScore=0.5&pageSize=100");
        var badRange = await admin.GetAsync("/admin/anomalies?minScore=1.4");
        var badPeriod = await admin.GetAsync("/admin/anomalies?dateFrom=2026-05-10T00:00:00Z&dateTo=2026-05-01T00:00:00Z");

        Assert.Contains(onlyFlagged!.Items, a => a.TransactionId == flagged);
        Assert.DoesNotContain(onlyFlagged.Items, a => a.TransactionId == usual);
        Assert.Contains(all!.Items, a => a.TransactionId == usual);
        Assert.DoesNotContain(high!.Items, a => a.TransactionId == usual);
        Assert.Equal(HttpStatusCode.BadRequest, badRange.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, badPeriod.StatusCode);
        var item = onlyFlagged.Items.Single(a => a.TransactionId == flagged);
        Assert.Equal((0.80m, 0.40m, 2500m), (item.Score, item.AmountScore, item.Amount));
    }

    // Filter po pošiljaocu i periodu transakcije
    [Fact]
    public async Task List_FiltersByUserAndPeriod()
    {
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");
        var (flagged, _) = await AddAnomaliesAsync();
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var transaction = await context.Transactions.AsNoTracking().SingleAsync(t => t.Id == flagged);
        var day = transaction.CreatedAt.ToString("yyyy-MM-dd");
        var next = transaction.CreatedAt.AddDays(1).ToString("yyyy-MM-dd");

        var byUser = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>(
            $"/admin/anomalies?userId={transaction.SenderUserId}");
        // Puno ime ("Ime Prezime"), kako ga admin upiše u pretragu
        var sender = await context.Users.AsNoTracking().SingleAsync(u => u.Id == transaction.SenderUserId);
        var byFullName = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>(
            $"/admin/anomalies?fts={sender.FirstName}%20{sender.LastName}");
        var otherUser = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>("/admin/anomalies?userId=999999");
        var inPeriod = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>(
            $"/admin/anomalies?dateFrom={day}T00:00:00Z&dateTo={next}T00:00:00Z&pageSize=100");
        var beforePeriod = await admin.GetFromJsonAsync<PagedResult<AnomalyResponse>>(
            $"/admin/anomalies?dateTo={day}T00:00:00Z&pageSize=100");

        Assert.Equal([flagged], byUser!.Items.Select(a => a.TransactionId));
        Assert.Equal([flagged], byFullName!.Items.Select(a => a.TransactionId));
        Assert.Empty(otherUser!.Items);
        Assert.Contains(inPeriod!.Items, a => a.TransactionId == flagged);
        Assert.DoesNotContain(beforePeriod!.Items, a => a.TransactionId == flagged);
    }
}
