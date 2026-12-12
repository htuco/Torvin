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

// Rute, statusi i auth zahtjeva za poništenje kroz cijeli HTTP tok. Pravila su u ReversalRequestServiceTests i
// ReversalApprovalTests. Baza je zajednička za klasu, pa svaki test pravi svoju transakciju
[Collection(ApiCollection.Name)]
public class ReversalRequestsApiTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private const string Reason = "Greškom sam poslao pogrešnoj osobi.";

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

    // Novi pošiljalac (60 BAM) i primalac (140 BAM) s transakcijom od 40 BAM, upisani direktno u bazu
    private async Task<(string SenderUsername, int TransactionId, int SenderCardId)> TransferAsync()
    {
        using var scope = factory.Services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
        var sender = await TestUsers.AddAsync(context, $"rv.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var receiver = await TestUsers.AddAsync(context, $"rv.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var senderCard = await TestCards.AddAsync(context, sender, 60m, isDefault: true, last4: "1111");
        var receiverCard = await TestCards.AddAsync(context, receiver, 140m, isDefault: true, last4: "2222");
        var transaction = await TestTransactions.AddAsync(context, senderCard, receiverCard, 40m);
        return (sender.Username, transaction.Id, senderCard.Id);
    }

    [Fact]
    public async Task Anonymous_GetsUnauthorized_AndWrongRole_GetsForbidden()
    {
        var anonymous = await ClientAsync(null);
        var user = await ClientAsync(ApiFactory.UserUsername);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/reversal-requests")).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync("/admin/reversal-requests")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await user.GetAsync("/admin/reversal-requests")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await user.PostAsync("/admin/reversal-requests/1/approve", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await admin.GetAsync("/reversal-requests")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden,
            (await admin.PostAsJsonAsync("/transactions/1/reversal-requests", new { reason = Reason })).StatusCode);
    }

    [Fact]
    public async Task RequestAndApprove_ReturnsCreated_ThenApprovedDetail_AndMoneyIsBack()
    {
        var (senderUsername, transactionId, senderCardId) = await TransferAsync();
        var sender = await ClientAsync(senderUsername);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");

        var create = await sender.PostAsJsonAsync($"/transactions/{transactionId}/reversal-requests", new { reason = Reason });
        Assert.Equal(HttpStatusCode.Created, create.StatusCode);
        var created = (await create.Content.ReadFromJsonAsync<ReversalRequestResponse>(Json))!;
        Assert.Equal(ReversalRequestStatus.Pending, created.Status);

        var duplicate = await sender.PostAsJsonAsync($"/transactions/{transactionId}/reversal-requests", new { reason = Reason });
        Assert.Equal(HttpStatusCode.BadRequest, duplicate.StatusCode);

        var mine = await sender.GetFromJsonAsync<PagedResult<ReversalRequestResponse>>(
            $"/reversal-requests?transactionId={transactionId}", Json);
        Assert.Equal(created.Id, Assert.Single(mine!.Items).Id);

        var approve = await admin.PostAsync($"/admin/reversal-requests/{created.Id}/approve", null);
        Assert.Equal(HttpStatusCode.OK, approve.StatusCode);
        var detail = (await approve.Content.ReadFromJsonAsync<ReversalRequestDetailResponse>(Json))!;
        Assert.Equal(ReversalRequestStatus.Approved, detail.Request.Status);
        Assert.Equal(TransactionStatusCodes.Reversed, detail.OriginalTransaction.TransactionStatusCode);
        Assert.NotNull(detail.CorrectiveTransactionReferenceNumber);

        var card = await sender.GetFromJsonAsync<CardResponse>($"/cards/{senderCardId}", Json);
        Assert.Equal(100m, card!.Balance);
    }

    [Fact]
    public async Task Reject_WithoutReason_IsBadRequest_WithFieldMessage()
    {
        var (senderUsername, transactionId, _) = await TransferAsync();
        var sender = await ClientAsync(senderUsername);
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");
        var create = await sender.PostAsJsonAsync($"/transactions/{transactionId}/reversal-requests", new { reason = Reason });
        var created = (await create.Content.ReadFromJsonAsync<ReversalRequestResponse>(Json))!;

        var reject = await admin.PostAsJsonAsync($"/admin/reversal-requests/{created.Id}/reject", new { });

        Assert.Equal(HttpStatusCode.BadRequest, reject.StatusCode);
        var error = await reject.Content.ReadFromJsonAsync<ErrorResponse>();
        Assert.Equal(["Obrazloženje je obavezno."], error!.Errors!["reason"]);

        var rejected = await admin.PostAsJsonAsync($"/admin/reversal-requests/{created.Id}/reject",
            new { reason = "Primalac je potvrdio uslugu." });
        Assert.Equal(HttpStatusCode.OK, rejected.StatusCode);
        var detail = (await rejected.Content.ReadFromJsonAsync<ReversalRequestDetailResponse>(Json))!;
        Assert.Equal(ReversalRequestStatus.Rejected, detail.Request.Status);
    }

    [Fact]
    public async Task OthersRequestOrTransaction_IsNotFound()
    {
        var (senderUsername, transactionId, _) = await TransferAsync();
        var sender = await ClientAsync(senderUsername);
        var other = await ClientAsync(ApiFactory.UserUsername);
        var create = await sender.PostAsJsonAsync($"/transactions/{transactionId}/reversal-requests", new { reason = Reason });
        var created = (await create.Content.ReadFromJsonAsync<ReversalRequestResponse>(Json))!;

        Assert.Equal(HttpStatusCode.NotFound, (await other.PostAsync($"/reversal-requests/{created.Id}/cancel", null)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound,
            (await other.PostAsJsonAsync($"/transactions/{transactionId}/reversal-requests", new { reason = Reason })).StatusCode);

        var cancel = await sender.PostAsync($"/reversal-requests/{created.Id}/cancel", null);
        Assert.Equal(HttpStatusCode.OK, cancel.StatusCode);
        Assert.Equal(ReversalRequestStatus.Cancelled,
            (await cancel.Content.ReadFromJsonAsync<ReversalRequestResponse>(Json))!.Status);
    }
}
