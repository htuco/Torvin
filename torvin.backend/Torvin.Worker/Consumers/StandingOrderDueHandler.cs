using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Services;

namespace Torvin.Worker.Consumers;

// Dospio trajni nalog: izvršenje radi TransactionService u jednoj DB transakciji. Neuspjelo plaćanje (npr. nedovoljno
// sredstava) je ishod, ne greška, pa se poruka potvrđuje. Ponavlja se samo greška obrade, npr. dva istovremena prenosa
// s iste kartice ili nedostupna baza
public sealed class StandingOrderDueHandler(
    TorvinDbContext context,
    ITransactionService transactions,
    RetryPolicy retry,
    ILogger<StandingOrderDueHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<StandingOrderDue>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, $"Izvršenje trajnog naloga {message.StandingOrderId}", async ct =>
        {
            // Pokušaj koji je pao poslije prvog snimanja ostavi praćene izmjene (balansi, pokušaj), a njegova DB
            // transakcija je vraćena. Novi pokušaj kreće od stanja u bazi
            context.ChangeTracker.Clear();
            await transactions.ExecuteStandingOrderAsync(message, ct);
            return true;
        }, _ => false, cancellationToken);
    }
}
