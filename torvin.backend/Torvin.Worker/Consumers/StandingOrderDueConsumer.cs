using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red dospjelih trajnih naloga (standing-order-due), koji puni StandingOrderScheduler
public sealed class StandingOrderDueConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<StandingOrderDueConsumer> logger)
    : ScopedQueueConsumer<StandingOrderDueHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.StandingOrderDue;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareStandingOrderDueQueuesAsync(channel, cancellationToken);
}
