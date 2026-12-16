using Microsoft.EntityFrameworkCore;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Worker.Consumers;

// Prvi put dostignut cilj štednje: notifikacija vlasniku. Naziv i ciljani iznos se čitaju iz baze
public sealed class SavingsGoalReachedHandler(
    TorvinDbContext context,
    NotificationWriter writer,
    RetryPolicy retry,
    ILogger<SavingsGoalReachedHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<SavingsGoalReached>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, "Notifikacija o cilju štednje", async ct =>
        {
            // Obrisan cilj se čita svjesno: korisnik ga smije isprazniti i obrisati prije nego što Worker stigne
            var goal = await context.SavingsGoals.AsNoTracking().IgnoreQueryFilters()
                .Where(g => g.Id == message.SavingsGoalId)
                .Select(g => new
                {
                    g.UserId,
                    g.Name,
                    g.TargetAmount,
                    CurrencyCode = g.Currency.Code,
                    g.AchievedAt,
                    g.IsDeleted,
                })
                .FirstOrDefaultAsync(ct);
            if (goal is null)
            {
                logger.LogError("Poruka {MessageId}: cilj štednje {SavingsGoalId} ne postoji, poruka ide u red neisporučenih.",
                    messageId, message.SavingsGoalId);
                return false;
            }

            if (goal.IsDeleted)
            {
                logger.LogInformation("Poruka {MessageId}: cilj štednje {SavingsGoalId} je obrisan, notifikacija se ne piše.",
                    messageId, message.SavingsGoalId);
                return true;
            }

            // API šalje poruku samo kad postavi AchievedAt. Bez njega je poruka greška pošiljaoca
            if (goal.AchievedAt is null)
            {
                logger.LogError("Poruka {MessageId}: cilj štednje {SavingsGoalId} nije dostignut, poruka ide u red neisporučenih.",
                    messageId, message.SavingsGoalId);
                return false;
            }

            NotificationDraft[] drafts =
            [
                NotificationTemplates.SavingsGoalReached(goal.UserId, message.SavingsGoalId, goal.Name,
                    NotificationTemplates.Amount(goal.TargetAmount, goal.CurrencyCode)),
            ];
            if (!await writer.AddOnceAsync(message.MessageId, drafts, ct))
            {
                logger.LogInformation("Poruka {MessageId} je već obrađena, notifikacija se ne ponavlja.", messageId);
            }

            return true;
        }, _ => false, cancellationToken);
    }
}
