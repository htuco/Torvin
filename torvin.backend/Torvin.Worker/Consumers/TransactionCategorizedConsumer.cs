using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red kategorija dodijeljenih poslije prenosa (transaction-categorized)
public sealed class TransactionCategorizedConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<TransactionCategorizedConsumer> logger)
    : ScopedQueueConsumer<TransactionCategorizedHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.TransactionCategorized;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareTransactionCategorizedQueuesAsync(channel, cancellationToken);
}
