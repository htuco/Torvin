extern alias worker;

using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using worker::Torvin.Worker.StandingOrders;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Zakazivač i handler trajnih naloga u Workeru. Zakazivač samo objavljuje dospjele aktivne naloge, a samo izvršenje
// (uslovni UPDATE) se testira nad SQL Serverom u StandingOrderExecutionSqlServerTests
public class StandingOrderWorkerTests
{
    private static StandingOrder Order(StandingOrderStatus status, DateTime? nextExecutionAt) => new()
    {
        UserId = 1,
        SourceCardId = 1,
        RecipientUserId = 2,
        Amount = 10m,
        Frequency = StandingOrderFrequency.Daily,
        StartDate = new DateOnly(2026, 1, 1),
        NextExecutionAt = nextExecutionAt,
        Status = status,
    };

    [Fact]
    public async Task PublishesOnlyDueActiveOrders_WithTheirTerm()
    {
        var options = TestDatabase.CreateOptions();
        await using (var context = new TorvinDbContext(options))
        {
            context.StandingOrders.AddRange(
                Order(StandingOrderStatus.Active, DateTime.UtcNow.AddHours(-2)),
                Order(StandingOrderStatus.Active, DateTime.UtcNow.AddHours(5)),
                Order(StandingOrderStatus.Paused, null),
                Order(StandingOrderStatus.Failed, null));
            await context.SaveChangesAsync();
        }

        var services = new ServiceCollection();
        services.AddScoped(_ => new TorvinDbContext(options));
        await using var provider = services.BuildServiceProvider();
        var publisher = new FakeMessagePublisher();
        var scheduler = new StandingOrderScheduler(provider.GetRequiredService<IServiceScopeFactory>(), publisher,
            Options.Create(new StandingOrderSchedulerOptions { IntervalSeconds = 60 }),
            NullLogger<StandingOrderScheduler>.Instance);

        await scheduler.PublishDueAsync(default);

        var (queue, message) = Assert.Single(publisher.Published);
        Assert.Equal(QueueNames.StandingOrderDue, queue);
        await using var check = new TorvinDbContext(options);
        var due = check.StandingOrders.Single(o => o.NextExecutionAt < DateTime.UtcNow);
        Assert.Equal((due.Id, due.NextExecutionAt!.Value), (((StandingOrderDue)message).StandingOrderId,
            ((StandingOrderDue)message).DueAt));
    }

    [Fact]
    public async Task InvalidMessage_GoesToDeadLetter()
    {
        var context = await NewContextAsync();
        var transactions = new TransactionService(context, new CurrentUserService(new HttpContextAccessor()),
            new FakeMessagePublisher(), new AuditService(context, new HttpContextAccessor()),
            NullLogger<TransactionService>.Instance);

        Assert.False(await StandingOrderHandler(context, transactions).HandleAsync(Invalid(), "id", default));
    }
}
