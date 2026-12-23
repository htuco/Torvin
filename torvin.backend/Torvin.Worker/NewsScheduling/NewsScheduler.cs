using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Torvin.Model.Messages;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Messaging;

namespace Torvin.Worker.NewsScheduling;

// Zakazivač obavijesti: u svakom krugu nađe objave kojima je došlo vrijeme, a notifikacija još nije poslana, i za
// svaku objavi NewsPublished. Objava odmah i zakazana idu istim putem. Objava koja još čeka u redu se u sljedećem krugu
// objavi ponovo, a handler takav duplikat preskoči, jer NotifiedAt postavlja samo jednom
public sealed class NewsScheduler(
    IServiceScopeFactory scopes,
    IMessagePublisher publisher,
    IOptions<NewsSchedulerOptions> options,
    ILogger<NewsScheduler> logger) : BackgroundService
{
    // Jedan krug objavi najviše ovoliko objava, a ostale sljedeći
    public const int BatchSize = 100;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var interval = TimeSpan.FromSeconds(options.Value.IntervalSeconds);
        using var timer = new PeriodicTimer(interval);

        // Prvi krug odmah pri startu, a ne tek poslije prvog intervala
        do
        {
            try
            {
                await PublishDueAsync(stoppingToken);
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                // Pad kruga (npr. baza ili RabbitMQ nakratko nedostupni) ne zaustavlja zakazivač
                logger.LogError(ex, "Krug zakazivača obavijesti nije uspio ({Error}). Sljedeći krug za {Interval} s.",
                    ex.GetType().Name, interval.TotalSeconds);
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }

    public async Task PublishDueAsync(CancellationToken cancellationToken)
    {
        await using var scope = scopes.CreateAsyncScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();

        var now = DateTime.UtcNow;
        var due = await context.News.AsNoTracking()
            .Where(n => n.NotifiedAt == null && n.PublishedAt <= now)
            .OrderBy(n => n.PublishedAt)
            .ThenBy(n => n.Id)
            .Take(BatchSize)
            .Select(n => n.Id)
            .ToListAsync(cancellationToken);

        foreach (var newsId in due)
        {
            await publisher.PublishAsync(QueueNames.NewsPublished, new NewsPublished(Guid.NewGuid(), newsId),
                cancellationToken);
        }

        if (due.Count > 0)
        {
            logger.LogInformation("Zakazivač je objavio {Count} obavijesti za notifikaciju.", due.Count);
        }
    }
}
