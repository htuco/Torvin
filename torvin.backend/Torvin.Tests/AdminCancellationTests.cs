using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StateMachines;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Admin otkazuje zahtjev za novac i trajni nalog: prelazi, razlog, audit, poruka i notifikacije. Sudar s plaćanjem i s
// izvršenjem u Workeru je u MoneyRequestSqlServerTests i StandingOrderExecutionSqlServerTests
[Collection(ApiCollection.Name)]
public class AdminCancellationTests(ApiFactory factory) : IClassFixture<ApiFactory>, IAsyncLifetime
{
    private const string Reason = "Prijava prevare";

    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };

    public Task InitializeAsync() => factory.SeedUsersAsync();

    public Task DisposeAsync() => Task.CompletedTask;

    private sealed class AdminUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed record Setup(TorvinDbContext Context, User Admin, User First, User Second, Card Card, FakeMessagePublisher Publisher)
    {
        private AuditService Audit => new(Context, new HttpContextAccessor());

        public MoneyRequestService Requests =>
            new(Context, new AdminUser(Admin.Id), Publisher, Audit, NullLogger<MoneyRequestService>.Instance);

        public StandingOrderService Orders =>
            new(Context, new AdminUser(Admin.Id), Publisher, Audit, NullLogger<StandingOrderService>.Instance);
    }

    private static async Task<Setup> NewAsync()
    {
        var context = await NewContextAsync();
        var admin = await TestUsers.AddAsync(context, "admin.otkaz", AppRoles.Admin);
        var first = await TestUsers.AddAsync(context, "podnosilac", AppRoles.User);
        var second = await TestUsers.AddAsync(context, "platilac", AppRoles.User);
        var card = await TestCards.AddAsync(context, first, 100m, last4: "7101");
        return new Setup(context, admin, first, second, card, new FakeMessagePublisher());
    }

    private static async Task<MoneyRequest> AddRequestAsync(TorvinDbContext context, User requester, User payer, Card card,
        MoneyRequestStatus status)
    {
        var request = new MoneyRequest
        {
            RequesterUserId = requester.Id, PayerUserId = payer.Id, Amount = 20m, CurrencyId = card.CurrencyId, Status = status,
        };
        context.MoneyRequests.Add(request);
        await context.SaveChangesAsync();
        return request;
    }

    private static async Task<StandingOrder> AddOrderAsync(TorvinDbContext context, User owner, User recipient, Card card,
        StandingOrderStatus status)
    {
        var order = new StandingOrder
        {
            UserId = owner.Id, SourceCardId = card.Id, RecipientUserId = recipient.Id, Amount = 35m,
            Frequency = StandingOrderFrequency.Monthly, StartDate = new DateOnly(2026, 1, 1), Status = status,
            NextExecutionAt = status == StandingOrderStatus.Active ? DateTime.UtcNow.AddDays(1) : null,
        };
        context.StandingOrders.Add(order);
        await context.SaveChangesAsync();
        return order;
    }

    private static AdminCancelRequest With(string? reason = Reason) => new() { Reason = reason };

    [Theory]
    [InlineData(MoneyRequestStatus.Pending)]
    [InlineData(MoneyRequestStatus.Accepted)]
    public async Task OpenRequest_IsCancelledWithReason_AndBothSidesAreNotifiedOnce(MoneyRequestStatus status)
    {
        var setup = await NewAsync();
        var request = await AddRequestAsync(setup.Context, setup.First, setup.Second, setup.Card, status);

        var response = await setup.Requests.CancelByAdminAsync(request.Id, With($"  {Reason} "));

        Assert.Equal((MoneyRequestStatus.Cancelled, Reason, null),
            (response.Status, response.CancellationReason, response.RejectionReason));
        var audit = await setup.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal((AuditActions.MoneyRequestStatusChanged, setup.Admin.Id), (audit.Action, audit.ActorUserId));
        Assert.Equal($$"""{"Status":"Cancelled","CancellationReason":"{{Reason}}"}""", audit.NewValues);

        var message = Assert.IsType<MoneyRequestStatusChanged>(Assert.Single(setup.Publisher.Published).Message);
        var handler = MoneyRequestHandler(setup.Context);
        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        var notifications = await setup.Context.Notifications.AsNoTracking().OrderBy(n => n.UserId).ToListAsync();
        Assert.Equal([setup.First.Id, setup.Second.Id], notifications.Select(n => n.UserId));
        Assert.Equal($"Administrator je otkazao zahtjev za 20,00 BAM. Platilac: Test platilac. Razlog: {Reason}",
            notifications[0].Message);
        Assert.Equal($"Administrator je otkazao zahtjev za 20,00 BAM. Podnosilac: Test podnosilac. Razlog: {Reason}",
            notifications[1].Message);
    }

    [Theory]
    [InlineData(MoneyRequestStatus.Paid, MoneyRequestStateMachine.PaidIsFinal)]
    [InlineData(MoneyRequestStatus.Rejected, MoneyRequestStateMachine.RejectedIsFinal)]
    [InlineData(MoneyRequestStatus.Cancelled, MoneyRequestStateMachine.SameStatus)]
    public async Task ClosedRequest_StaysAsItIs(MoneyRequestStatus status, string message)
    {
        var setup = await NewAsync();
        var request = await AddRequestAsync(setup.Context, setup.First, setup.Second, setup.Card, status);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => setup.Requests.CancelByAdminAsync(request.Id, With()));

        Assert.Equal(message, exception.Message);
        Assert.Null((await setup.Context.MoneyRequests.AsNoTracking().SingleAsync()).CancellationReason);
        Assert.Empty(setup.Publisher.Published);
    }

    [Theory]
    [InlineData(StandingOrderStatus.Active)]
    [InlineData(StandingOrderStatus.Paused)]
    public async Task OpenOrder_IsCancelledWithReason_AndOwnerIsNotifiedOnce(StandingOrderStatus status)
    {
        var setup = await NewAsync();
        var order = await AddOrderAsync(setup.Context, setup.First, setup.Second, setup.Card, status);

        // Nalog blokiranog korisnika se i dalje može zaustaviti
        setup.First.IsActive = false;
        await setup.Context.SaveChangesAsync();
        var response = await setup.Orders.CancelByAdminAsync(order.Id, With());

        Assert.Equal((StandingOrderStatus.Cancelled, Reason, null),
            (response.Status, response.CancellationReason, response.NextExecutionAt));
        var audit = await setup.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal((AuditActions.StandingOrderStatusChanged, setup.Admin.Id), (audit.Action, audit.ActorUserId));
        Assert.Contains(Reason, audit.Description);

        var message = Assert.IsType<StandingOrderCancelled>(Assert.Single(setup.Publisher.Published).Message);
        var handler = StandingOrderCancelledHandler(setup.Context);
        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        var notification = await setup.Context.Notifications.AsNoTracking().SingleAsync();
        Assert.Equal((setup.First.Id, order.Id), (notification.UserId, notification.RelatedEntityId));
        Assert.Equal($"Administrator je otkazao trajni nalog za 35,00 BAM. Primalac: Test platilac. Razlog: {Reason}",
            notification.Message);
    }

    [Theory]
    [InlineData(StandingOrderStatus.Completed, StandingOrderStateMachine.CompletedIsFinal)]
    [InlineData(StandingOrderStatus.Failed, StandingOrderStateMachine.FailedIsFinal)]
    [InlineData(StandingOrderStatus.Cancelled, StandingOrderStateMachine.SameStatus)]
    public async Task ClosedOrder_StaysAsItIs(StandingOrderStatus status, string message)
    {
        var setup = await NewAsync();
        var order = await AddOrderAsync(setup.Context, setup.First, setup.Second, setup.Card, status);

        var exception = await Assert.ThrowsAsync<BusinessException>(() => setup.Orders.CancelByAdminAsync(order.Id, With()));

        Assert.Equal(message, exception.Message);
        Assert.Empty(setup.Publisher.Published);
    }

    [Fact]
    public async Task ReasonIsRequired_AndMissingRecordsAreNotFound()
    {
        var setup = await NewAsync();
        var order = await AddOrderAsync(setup.Context, setup.First, setup.Second, setup.Card, StandingOrderStatus.Active);
        var request = await AddRequestAsync(setup.Context, setup.First, setup.Second, setup.Card, MoneyRequestStatus.Pending);

        foreach (var reason in new[] { null, "      ", " ab ", new string('x', AdminCancelRequest.ReasonMaxLength + 1) })
        {
            var onOrder = await Assert.ThrowsAsync<ValidationException>(() => setup.Orders.CancelByAdminAsync(order.Id, With(reason)));
            var onRequest = await Assert.ThrowsAsync<ValidationException>(() => setup.Requests.CancelByAdminAsync(request.Id, With(reason)));
            Assert.Equal([AdminCancelRequest.ReasonLengthMessage], onOrder.Errors["reason"]);
            Assert.Equal([AdminCancelRequest.ReasonLengthMessage], onRequest.Errors["reason"]);
        }

        await Assert.ThrowsAsync<NotFoundException>(() => setup.Orders.CancelByAdminAsync(9999, With()));
        await Assert.ThrowsAsync<NotFoundException>(() => setup.Requests.CancelByAdminAsync(9999, With()));
    }

    // Otkazan od vlasnika nema razlog, pa poruka o njemu nije ispravna
    [Fact]
    public async Task OrderMessageWithoutReason_GoesToDeadLetter()
    {
        var setup = await NewAsync();
        var order = await AddOrderAsync(setup.Context, setup.First, setup.Second, setup.Card, StandingOrderStatus.Cancelled);
        var handler = StandingOrderCancelledHandler(setup.Context);

        Assert.False(await handler.HandleAsync(Body(new StandingOrderCancelled(Guid.NewGuid(), order.Id)), "id", default));
        Assert.False(await handler.HandleAsync(Body(new StandingOrderCancelled(Guid.NewGuid(), 9999)), "id", default));
        Assert.False(await handler.HandleAsync(Invalid(), "id", default));
        Assert.False(await setup.Context.Notifications.AnyAsync());
    }

    private async Task<HttpClient> ClientAsync(string username, string app)
    {
        var client = factory.CreateClient();
        var login = await client.PostAsJsonAsync("/auth/login", new { login = username, password = TestUsers.Password, app });
        var token = (await login.Content.ReadFromJsonAsync<LoginResponse>())!.Token;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    [Fact]
    public async Task Endpoints_AreForAdminOnly_AndNeedReason()
    {
        int requestId, orderId;
        using (var scope = factory.Services.CreateScope())
        {
            var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();
            var first = await TestUsers.AddAsync(context, $"ac1.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var second = await TestUsers.AddAsync(context, $"ac2.{Guid.NewGuid():N}"[..30], AppRoles.User);
            var card = await TestCards.AddAsync(context, first, 0m);
            requestId = (await AddRequestAsync(context, first, second, card, MoneyRequestStatus.Pending)).Id;
            orderId = (await AddOrderAsync(context, first, second, card, StandingOrderStatus.Active)).Id;
        }

        var user = await ClientAsync(ApiFactory.UserUsername, "Mobile");
        var admin = await ClientAsync(ApiFactory.AdminUsername, "Desktop");
        string[] urls = [$"/admin/money-requests/{requestId}/cancel", $"/admin/standing-orders/{orderId}/cancel"];
        foreach (var url in urls)
        {
            Assert.Equal(HttpStatusCode.Forbidden, (await user.PostAsJsonAsync(url, new { reason = Reason })).StatusCode);
            var empty = await admin.PostAsJsonAsync(url, new { });
            Assert.Equal(["Razlog je obavezan."], (await empty.Content.ReadFromJsonAsync<ErrorResponse>())!.Errors!["reason"]);
        }

        var request = await (await admin.PostAsJsonAsync(urls[0], new { reason = Reason }))
            .Content.ReadFromJsonAsync<AdminMoneyRequestResponse>(Json);
        var order = await (await admin.PostAsJsonAsync(urls[1], new { reason = Reason }))
            .Content.ReadFromJsonAsync<StandingOrderResponse>(Json);
        Assert.Equal((MoneyRequestStatus.Cancelled, Reason), (request!.Status, request.CancellationReason));
        Assert.Equal((StandingOrderStatus.Cancelled, Reason), (order!.Status, order.CancellationReason));
    }
}
