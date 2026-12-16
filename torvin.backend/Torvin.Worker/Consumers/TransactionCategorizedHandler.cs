using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Worker.Budgets;

namespace Torvin.Worker.Consumers;

// Kategorija dodijeljena poslije prenosa: ista provjera budžeta kao za knjiženu transakciju
public sealed class TransactionCategorizedHandler(
    TorvinDbContext context,
    BudgetChecker checker,
    RetryPolicy retry,
    ILogger<TransactionCategorizedHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<TransactionCategorized>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, "Provjera budžeta poslije kategorije", ct =>
        {
            context.ChangeTracker.Clear();
            return checker.CheckAsync(message.TransactionId, message.MessageId, ct);
        }, _ => false, cancellationToken);
    }
}
