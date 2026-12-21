using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red budžeta vezan za fanout exchange transaction-completed
public sealed class TransactionBudgetConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<TransactionBudgetConsumer> logger)
    : ScopedQueueConsumer<TransactionBudgetHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.TransactionBudget;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareTransactionCompletedAsync(channel, cancellationToken);
}
