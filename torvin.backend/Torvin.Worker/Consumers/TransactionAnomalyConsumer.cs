using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red anomalija vezan za fanout exchange transaction-completed
public sealed class TransactionAnomalyConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<TransactionAnomalyConsumer> logger)
    : ScopedQueueConsumer<TransactionAnomalyHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.TransactionAnomalies;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareTransactionCompletedAsync(channel, cancellationToken);
}
