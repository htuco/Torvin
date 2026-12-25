extern alias worker;

using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Services.Database;
using Torvin.Services.Notifications;
using Torvin.Services.Services;
using worker::Torvin.Worker.Consumers;

namespace Torvin.Tests;

// Baza u memoriji i handleri Workera kakve ih pravi DI, s ponovnim pokušajima bez čekanja
internal static class NotificationHandlerFixture
{
    public static async Task<TorvinDbContext> NewContextAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        return context;
    }

    public static RetryPolicy Retry() =>
        new(NullLogger<RetryPolicy>.Instance) { Delay = (_, _) => Task.CompletedTask };

    public static TransactionCompletedHandler TransactionHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<TransactionCompletedHandler>.Instance);

    public static CardStatusChangedHandler CardHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<CardStatusChangedHandler>.Instance);

    public static MoneyRequestStatusChangedHandler MoneyRequestHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<MoneyRequestStatusChangedHandler>.Instance);

    public static ReversalDecidedHandler ReversalHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<ReversalDecidedHandler>.Instance);

    public static SavingsGoalReachedHandler SavingsHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<SavingsGoalReachedHandler>.Instance);

    public static NewsPublishedHandler NewsHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<NewsPublishedHandler>.Instance);

    public static StandingOrderCancelledHandler StandingOrderCancelledHandler(TorvinDbContext context) =>
        new(context, new NotificationWriter(context), Retry(), NullLogger<StandingOrderCancelledHandler>.Instance);

    public static StandingOrderDueHandler StandingOrderHandler(TorvinDbContext context, ITransactionService transactions) =>
        new(context, transactions, Retry(), NullLogger<StandingOrderDueHandler>.Instance);

    // Isto tijelo koje šalje RabbitMqPublisher
    public static ReadOnlyMemory<byte> Body<T>(T message) => JsonSerializer.SerializeToUtf8Bytes(message);

    public static ReadOnlyMemory<byte> Invalid() => Encoding.UTF8.GetBytes("nije json");
}
