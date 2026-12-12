using Microsoft.EntityFrameworkCore;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Worker.Consumers;

// Odluka o zahtjevu za poništenje: odobren ide podnosiocu (novac vraćen) i primaocu originala (novac skinut), odbijen
// samo podnosiocu, s obrazloženjem. Email podnosiocu je posebna poruka na redu email
public sealed class ReversalDecidedHandler(
    TorvinDbContext context,
    NotificationWriter writer,
    RetryPolicy retry,
    ILogger<ReversalDecidedHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<ReversalDecided>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        // API šalje samo odluke. Bilo šta drugo je greška pošiljaoca, pa ide u red neisporučenih umjesto da se potvrdi
        if (message.NewStatus is not (ReversalRequestStatus.Approved or ReversalRequestStatus.Rejected))
        {
            logger.LogError("Poruka {MessageId}: status {Status} nije odluka o poništenju, poruka ide u red neisporučenih.",
                messageId, message.NewStatus);
            return false;
        }

        return await retry.RunAsync(messageId, "Notifikacija o poništenju", async ct =>
        {
            var reversal = await context.ReversalRequests.AsNoTracking()
                .Where(r => r.Id == message.ReversalRequestId)
                .Select(r => new
                {
                    r.RequestedByUserId,
                    r.Transaction.ReceiverUserId,
                    r.Transaction.ReferenceNumber,
                    r.Transaction.Amount,
                    CurrencyCode = r.Transaction.Currency.Code,
                    ReceiverCardLast4 = r.Transaction.ReceiverCard!.Last4Digits,
                    r.DecisionReason,
                })
                .FirstOrDefaultAsync(ct);
            if (reversal is null)
            {
                logger.LogError("Poruka {MessageId}: zahtjev za poništenje {ReversalRequestId} ne postoji, poruka ide u red neisporučenih.",
                    messageId, message.ReversalRequestId);
                return false;
            }

            if (message.NewStatus == ReversalRequestStatus.Rejected && string.IsNullOrWhiteSpace(reversal.DecisionReason))
            {
                logger.LogError("Poruka {MessageId}: odbijen zahtjev za poništenje {ReversalRequestId} nema obrazloženje, poruka ide u red neisporučenih.",
                    messageId, message.ReversalRequestId);
                return false;
            }

            var amount = NotificationTemplates.Amount(reversal.Amount, reversal.CurrencyCode);
            NotificationDraft[] drafts = message.NewStatus == ReversalRequestStatus.Approved
                ?
                [
                    NotificationTemplates.ReversalApproved(reversal.RequestedByUserId, message.ReversalRequestId,
                        reversal.ReferenceNumber, amount),
                    NotificationTemplates.ReversalDebited(reversal.ReceiverUserId, message.ReversalRequestId,
                        reversal.ReferenceNumber, amount, reversal.ReceiverCardLast4),
                ]
                :
                [
                    NotificationTemplates.ReversalRejected(reversal.RequestedByUserId, message.ReversalRequestId,
                        reversal.ReferenceNumber, reversal.DecisionReason!),
                ];

            if (!await writer.AddOnceAsync(message.MessageId, drafts, ct))
            {
                logger.LogInformation("Poruka {MessageId} je već obrađena, notifikacije se ne ponavljaju.", messageId);
            }

            return true;
        }, _ => false, cancellationToken);
    }
}
