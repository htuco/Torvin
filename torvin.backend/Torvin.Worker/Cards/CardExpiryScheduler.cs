using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Messaging;
using Torvin.Services.StandingOrders;

namespace Torvin.Worker.Cards;

// Zakazivač isteka kartica: jednom dnevno, poslije ponoći po sarajevskom vremenu, za svaku karticu kojoj je prošao zadnji
// dan važenja objavi CardExpiryDue. Status mijenja consumer, pa istek ima ponovne pokušaje i red neisporučenih
public sealed class CardExpiryScheduler(
    IServiceScopeFactory scopes,
    IMessagePublisher publisher,
    ILogger<CardExpiryScheduler> logger) : BackgroundService
{
    public const int BatchSize = 100;

    // Pet minuta poslije ponoći, da mala razlika u satu ne pokrene krug dok je još stari dan
    public static readonly TimeOnly RunTime = new(0, 5);
    public static readonly TimeSpan RetryDelay = TimeSpan.FromMinutes(5);

    private static readonly string[] ExpirableStatuses =
        [CardStatusCodes.Pending, CardStatusCodes.Active, CardStatusCodes.Blocked];

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // Prvi krug odmah pri startu, da se nadoknadi dan u kojem je Worker bio ugašen
        while (!stoppingToken.IsCancellationRequested)
        {
            TimeSpan delay;
            try
            {
                await PublishDueAsync(stoppingToken);
                var now = DateTime.UtcNow;
                delay = NextRunUtc(now) - now;
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                // Pad kruga (npr. baza ili RabbitMQ nakratko nedostupni) ne smije odgoditi istek za cijeli dan
                delay = RetryDelay;
                logger.LogError(ex, "Krug zakazivača isteka kartica nije uspio ({Error}). Novi pokušaj za {Delay} min.",
                    ex.GetType().Name, delay.TotalMinutes);
            }

            await Task.Delay(delay, stoppingToken);
        }
    }

    // 00:05 sljedećeg lokalnog dana. Dan s promjenom sata ima 23 ili 25 sati, pa se računa datum, a ne razmak od 24 h
    public static DateTime NextRunUtc(DateTime utcNow) => TimeZoneInfo.ConvertTimeToUtc(
        NextRunCalculator.LocalDate(utcNow).AddDays(1).ToDateTime(RunTime, DateTimeKind.Unspecified), NextRunCalculator.Zone);

    public async Task PublishDueAsync(CancellationToken cancellationToken)
    {
        await using var scope = scopes.CreateAsyncScope();
        var context = scope.ServiceProvider.GetRequiredService<TorvinDbContext>();

        var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
        var lastId = 0;
        var total = 0;
        List<int> batch;
        do
        {
            batch = await context.Cards.AsNoTracking()
                .Where(c => c.Id > lastId && c.ExpiresAt < today && ExpirableStatuses.Contains(c.CardStatus.Code))
                .OrderBy(c => c.Id)
                .Take(BatchSize)
                .Select(c => c.Id)
                .ToListAsync(cancellationToken);
            foreach (var cardId in batch)
            {
                await publisher.PublishAsync(QueueNames.CardExpiryDue, new CardExpiryDue(Guid.NewGuid(), cardId), cancellationToken);
                lastId = cardId;
            }

            total += batch.Count;
        }
        while (batch.Count == BatchSize);

        if (total > 0)
        {
            logger.LogInformation("Zakazivač je objavio istek za {Count} kartica.", total);
        }
    }
}
