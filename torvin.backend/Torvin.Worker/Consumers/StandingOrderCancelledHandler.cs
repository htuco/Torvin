using Microsoft.EntityFrameworkCore;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Worker.Consumers;

// Trajni nalog koji je otkazao administrator: notifikacija vlasniku s razlogom. Primalac za nalog ne zna, pa ne dobija ništa
public sealed class StandingOrderCancelledHandler(
    TorvinDbContext context,
    NotificationWriter writer,
    RetryPolicy retry,
    ILogger<StandingOrderCancelledHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<StandingOrderCancelled>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, "Notifikacija o otkazanom trajnom nalogu", async ct =>
        {
            var order = await context.StandingOrders.AsNoTracking()
                .Where(o => o.Id == message.StandingOrderId)
                .Select(o => new
                {
                    o.UserId,
                    o.Amount,
                    CurrencyCode = o.SourceCard.Currency.Code,
                    RecipientName = o.RecipientUser.FirstName + " " + o.RecipientUser.LastName,
                    o.CancellationReason,
                })
                .FirstOrDefaultAsync(ct);

            // API šalje poruku samo kad upiše razlog. Bez njega je poruka greška pošiljaoca
            if (order?.CancellationReason is null)
            {
                logger.LogError("Poruka {MessageId}: trajni nalog {StandingOrderId} ne postoji ili ga nije otkazao administrator, poruka ide u red neisporučenih.",
                    messageId, message.StandingOrderId);
                return false;
            }

            var draft = NotificationTemplates.StandingOrderCancelledByAdmin(order.UserId, message.StandingOrderId,
                NotificationTemplates.Amount(order.Amount, order.CurrencyCode), order.RecipientName, order.CancellationReason);
            if (!await writer.AddOnceAsync(message.MessageId, [draft], ct))
            {
                logger.LogInformation("Poruka {MessageId} je već obrađena, notifikacija se ne ponavlja.", messageId);
            }

            return true;
        }, _ => false, cancellationToken);
    }
}
