using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Messaging;

namespace Torvin.Worker.StandingOrders;

// Zakazivač trajnih naloga: u svakom krugu nađe dospjele aktivne naloge i za svaki objavi StandingOrderDue. Ne
// izvršava ništa sam, pa izvršenje ima isti retry i red neisporučenih kao ostale poruke. Nalog koji još čeka u redu se
// u sljedećem krugu objavi ponovo, a izvršenje takav duplikat preskoči
public sealed class StandingOrderScheduler(
    IServiceScopeFactory scopes,
    IMessagePublisher publisher,
    IOptions<StandingOrderSchedulerOptions> options,
    ILogger<StandingOrderScheduler> logger) : BackgroundService
{
    // Jedan krug objavi najviše ovoliko naloga, a ostale sljedeći. Ograničava upit i broj poruka kad se dospjeli
    // nalozi nakupe (npr. Worker je bio ugašen)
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
                logger.LogError(ex, "Krug zakazivača trajnih naloga nije uspio ({Error}). Sljedeći krug za {Interval} s.",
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
        var due = await context.StandingOrders.AsNoTracking()
            .Where(o => o.Status == StandingOrderStatus.Active && o.NextExecutionAt <= now)
            .OrderBy(o => o.NextExecutionAt)
            .ThenBy(o => o.Id)
            .Take(BatchSize)
            .Select(o => new { o.Id, DueAt = o.NextExecutionAt!.Value })
            .ToListAsync(cancellationToken);

        foreach (var order in due)
        {
            await publisher.PublishAsync(QueueNames.StandingOrderDue,
                new StandingOrderDue(Guid.NewGuid(), order.Id, order.DueAt), cancellationToken);
        }

        if (due.Count > 0)
        {
            logger.LogInformation("Zakazivač je objavio {Count} dospjelih trajnih naloga.", due.Count);
        }
    }
}
