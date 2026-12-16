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

namespace Torvin.Tests;

// Budžet i kategorija transakcije kroz HTTP: role, statusi i pregled mjeseca
[Collection(ApiCollection.Name)]
public class BudgetsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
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

    // Moj trošak od 90 u kategoriji Hrana (id 1), knjižen danas
    private async Task<(int TransactionId, int CurrencyId)> SpendAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var me = await context.Users.SingleAsync(u => u.Username == ApiFactory.UserUsername);
        var other = await TestUsers.AddAsync(context, $"budzet.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var from = await TestCards.AddAsync(context, me, 500m, last4: "6060");
        var to = await TestCards.AddAsync(context, other, 0m, last4: "6161");
        var transaction = await TestTransactions.AddAsync(context, from, to, 90m, createdAt: DateTime.UtcNow);
        return (transaction.Id, from.CurrencyId);
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndAdminForbidden()
    {
        var anonymous = await ClientAsync(null, "Mobile");
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/budgets")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/budgets")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden,
            (await admin.PutAsJsonAsync("/transactions/1/category", new { transactionCategoryId = 1 })).StatusCode);
    }

    [Fact]
    public async Task CategoryThenBudget_ShowsSpendingOfCurrentMonth()
    {
        var client = await ClientAsync(ApiFactory.UserUsername, "Mobile");
        var (transactionId, currencyId) = await SpendAsync();
        var (year, month) = Services.Budgets.BudgetMath.MonthOf(DateTime.UtcNow);

        var categorized = await client.PutAsJsonAsync($"/transactions/{transactionId}/category", new { transactionCategoryId = 1 });
        var created = await client.PostAsJsonAsync("/budgets",
            new { transactionCategoryId = 1, currencyId, year, month, limitAmount = 100m });
        var duplicate = await client.PostAsJsonAsync("/budgets",
            new { transactionCategoryId = 1, currencyId, year, month, limitAmount = 100m });
        var budget = (await created.Content.ReadFromJsonAsync<BudgetResponse>(Json))!;
        var badMonth = await client.GetAsync("/budgets?month=2026-5");

        Assert.Equal(HttpStatusCode.OK, categorized.StatusCode);
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, duplicate.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, badMonth.StatusCode);
        Assert.True(budget.SpentAmount >= 90m);
        Assert.NotEqual(BudgetState.Ok, budget.State);
    }
}
