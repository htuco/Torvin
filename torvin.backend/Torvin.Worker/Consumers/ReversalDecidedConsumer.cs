using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red odluka admina o zahtjevima za poništenje (reversal-decided)
public sealed class ReversalDecidedConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<ReversalDecidedConsumer> logger)
    : ScopedQueueConsumer<ReversalDecidedHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.ReversalDecided;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareReversalDecidedQueuesAsync(channel, cancellationToken);
}
