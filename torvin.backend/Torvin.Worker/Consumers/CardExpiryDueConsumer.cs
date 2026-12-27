using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red kartica kojima je prošao datum isteka (card-expiry-due)
public sealed class CardExpiryDueConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<CardExpiryDueConsumer> logger)
    : ScopedQueueConsumer<CardExpiryDueHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.CardExpiryDue;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareCardExpiryDueQueuesAsync(channel, cancellationToken);
}
