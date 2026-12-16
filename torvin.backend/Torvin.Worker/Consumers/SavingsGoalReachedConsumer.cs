using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red prvi put dostignutih ciljeva štednje (savings-goal-reached)
public sealed class SavingsGoalReachedConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<SavingsGoalReachedConsumer> logger)
    : ScopedQueueConsumer<SavingsGoalReachedHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.SavingsGoalReached;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareSavingsGoalReachedQueuesAsync(channel, cancellationToken);
}
