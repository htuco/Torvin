using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red novih zahtjeva za novac i njihovih prelaza (money-request-status)
public sealed class MoneyRequestStatusChangedConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<MoneyRequestStatusChangedConsumer> logger)
    : ScopedQueueConsumer<MoneyRequestStatusChangedHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.MoneyRequestStatus;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareMoneyRequestStatusQueuesAsync(channel, cancellationToken);
}
