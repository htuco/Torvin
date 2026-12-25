using Microsoft.EntityFrameworkCore;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Notifications;

namespace Torvin.Worker.Consumers;

// Novi zahtjev za novac i njegovi prelazi: notifikaciju dobija druga strana, ne onaj ko je upravo nešto uradio. Nov i
// otkazan zahtjev idu platiocu, prihvaćen i odbijen (s razlogom) podnosiocu. Kad otkaže administrator, notifikaciju s
// razlogom dobijaju obje strane
public sealed class MoneyRequestStatusChangedHandler(
    TorvinDbContext context,
    NotificationWriter writer,
    RetryPolicy retry,
    ILogger<MoneyRequestStatusChangedHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<MoneyRequestStatusChanged>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, "Notifikacija o zahtjevu za novac", async ct =>
        {
            var request = await context.MoneyRequests.AsNoTracking()
                .Where(r => r.Id == message.MoneyRequestId)
                .Select(r => new
                {
                    r.RequesterUserId,
                    r.PayerUserId,
                    RequesterName = r.RequesterUser.FirstName + " " + r.RequesterUser.LastName,
                    PayerName = r.PayerUser.FirstName + " " + r.PayerUser.LastName,
                    r.Amount,
                    CurrencyCode = r.Currency.Code,
                    r.Note,
                    r.RejectionReason,
                    r.CancellationReason,
                })
                .FirstOrDefaultAsync(ct);
            if (request is null)
            {
                logger.LogError("Poruka {MessageId}: zahtjev za novac {MoneyRequestId} ne postoji, poruka ide u red neisporučenih.",
                    messageId, message.MoneyRequestId);
                return false;
            }

            var amount = NotificationTemplates.Amount(request.Amount, request.CurrencyCode);
            NotificationDraft[] drafts = message.NewStatus switch
            {
                MoneyRequestStatus.Pending => [NotificationTemplates.MoneyRequestReceived(request.PayerUserId,
                    message.MoneyRequestId, amount, request.Note, request.RequesterName)],
                MoneyRequestStatus.Accepted => [NotificationTemplates.MoneyRequestAccepted(request.RequesterUserId,
                    message.MoneyRequestId, amount, request.PayerName)],
                MoneyRequestStatus.Rejected => [NotificationTemplates.MoneyRequestRejected(request.RequesterUserId,
                    message.MoneyRequestId, amount, request.PayerName, request.RejectionReason ?? "")],
                MoneyRequestStatus.Cancelled when request.CancellationReason is { } reason =>
                [
                    NotificationTemplates.MoneyRequestCancelledByAdmin(request.RequesterUserId, message.MoneyRequestId, amount,
                        $"Platilac: {request.PayerName}", reason),
                    NotificationTemplates.MoneyRequestCancelledByAdmin(request.PayerUserId, message.MoneyRequestId, amount,
                        $"Podnosilac: {request.RequesterName}", reason),
                ],
                MoneyRequestStatus.Cancelled => [NotificationTemplates.MoneyRequestCancelled(request.PayerUserId,
                    message.MoneyRequestId, amount, request.RequesterName)],
                _ => [],
            };

            // Plaćanje API ne šalje ovom porukom (obje strane obavještava TransactionCompleted), pa se takva poruka
            // samo potvrđuje, bez druge notifikacije za isti prenos
            if (drafts.Length == 0)
            {
                logger.LogInformation("Poruka {MessageId}: prelaz u {Status} ne pravi notifikaciju.", messageId, message.NewStatus);
                return true;
            }

            if (!await writer.AddOnceAsync(message.MessageId, drafts, ct))
            {
                logger.LogInformation("Poruka {MessageId} je već obrađena, notifikacija se ne ponavlja.", messageId);
            }

            return true;
        }, _ => false, cancellationToken);
    }
}
