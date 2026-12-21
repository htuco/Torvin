using RabbitMQ.Client;
using Torvin.Model.Messages;
using Torvin.Services.Messaging;

namespace Torvin.Worker.Consumers;

// Red objavljenih obavijesti (news-published)
public sealed class NewsPublishedConsumer(
    RabbitMqConnectionProvider connections,
    IServiceScopeFactory scopes,
    ILogger<NewsPublishedConsumer> logger)
    : ScopedQueueConsumer<NewsPublishedHandler>(connections, scopes, logger)
{
    protected override string Queue => QueueNames.NewsPublished;

    protected override Task DeclareAsync(IChannel channel, CancellationToken cancellationToken) =>
        RabbitMqTopology.DeclareNewsPublishedQueuesAsync(channel, cancellationToken);
}
