using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Services;

namespace Torvin.Worker.Consumers;

// Istekla kartica: prelaz, pauzu naloga i notifikaciju radi CardService u jednom snimanju. Kartica koja je već istekla,
// zatvorena ili još važi je ishod, ne greška, pa se poruka potvrđuje
public sealed class CardExpiryDueHandler(
    TorvinDbContext context,
    ICardService cards,
    RetryPolicy retry,
    ILogger<CardExpiryDueHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<CardExpiryDue>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, $"Istek kartice {message.CardId}", async ct =>
        {
            // Pokušaj koji je pao pri snimanju (npr. istovremeni prenos s kartice) kreće od stanja u bazi
            context.ChangeTracker.Clear();
            await cards.ExpireAsync(message, ct);
            return true;
        }, _ => false, cancellationToken);
    }
}
