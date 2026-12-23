using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Worker.Consumers;

// Objavljena obavijest: svaki aktivan korisnik s potvrđenim emailom dobija sistemsku notifikaciju. Zakazivač istu
// objavu može poslati više puta (nova poruka u svakom krugu dok čeka), pa jedinstvenost čuva NotifiedAt, a ne Id poruke:
// uslovni UPDATE ga postavi samo jednom, u istoj DB transakciji s upisom notifikacija
public sealed class NewsPublishedHandler(
    TorvinDbContext context,
    NotificationWriter writer,
    RetryPolicy retry,
    ILogger<NewsPublishedHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<NewsPublished>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, $"Notifikacije o obavijesti {message.NewsId}", async ct =>
        {
            context.ChangeTracker.Clear();
            await using var dbTransaction = await context.Database.BeginTransactionAsync(ct);

            // Obrisana, pomjerena u budućnost ili već obrađena objava ne mijenja nijedan red. Filter mekog brisanja
            // važi i ovdje. ModifiedAt se postavlja ručno, jer UPDATE ide mimo AuditFieldsInterceptor-a
            var now = DateTime.UtcNow;
            var claimed = await context.News
                .Where(n => n.Id == message.NewsId && n.NotifiedAt == null && n.PublishedAt <= now)
                .ExecuteUpdateAsync(setters => setters
                    .SetProperty(n => n.NotifiedAt, now)
                    .SetProperty(n => n.ModifiedAt, now), ct);
            if (claimed == 0)
            {
                logger.LogInformation("Poruka {MessageId}: obavijest {NewsId} je već obrađena, obrisana ili još nije dospjela.",
                    messageId, message.NewsId);
                return true;
            }

            var title = await context.News.AsNoTracking()
                .Where(n => n.Id == message.NewsId)
                .Select(n => n.Title)
                .FirstAsync(ct);
            var recipientIds = await context.Users.AsNoTracking()
                .Where(u => u.IsActive && u.EmailConfirmed && u.Role.Name == AppRoles.User)
                .Select(u => u.Id)
                .ToListAsync(ct);

            // Sve notifikacije idu u jednom snimanju (EF ih šalje u batchevima), ne po korisniku
            var drafts = recipientIds.Select(id => NotificationTemplates.NewsPublished(id, message.NewsId, title)).ToList();
            await writer.AddOnceAsync(message.MessageId, drafts, ct);
            await dbTransaction.CommitAsync(ct);

            logger.LogInformation("Poruka {MessageId}: obavijest {NewsId} poslana kao notifikacija za {Count} korisnika.",
                messageId, message.NewsId, drafts.Count);
            return true;
        }, _ => false, cancellationToken);
    }
}
