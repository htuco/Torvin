using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red trajnih naloga koje je otkazao administrator (standing-order-cancelled)
public sealed class StandingOrderCancelledConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<StandingOrderCancelledConsumer> logger)
    : ScopedQueueConsumer<StandingOrderCancelledHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.StandingOrderCancelled;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareStandingOrderCancelledQueuesAsync(channel, cancellationToken);
}
