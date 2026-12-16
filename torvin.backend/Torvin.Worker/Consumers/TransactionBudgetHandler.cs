using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Worker.Budgets;

namespace Torvin.Worker.Consumers;

// Knjižena transakcija: provjera budžeta pošiljaoca za njenu kategoriju (BudgetChecker)
public sealed class TransactionBudgetHandler(
    TorvinDbContext context,
    BudgetChecker checker,
    RetryPolicy retry,
    ILogger<TransactionBudgetHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<TransactionCompleted>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, "Provjera budžeta", ct =>
        {
            // Pokušaj koji je pao na konfliktu ostavi praćen budžet sa starom razinom. Novi kreće od stanja u bazi
            context.ChangeTracker.Clear();
            return checker.CheckAsync(message.TransactionId, message.MessageId, ct);
        }, _ => false, cancellationToken);
    }
}
