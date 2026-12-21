using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Worker.Anomalies;

namespace Torvin.Worker.Consumers;

// Knjižena transakcija: skor anomalije (AnomalyChecker)
public sealed class TransactionAnomalyHandler(
    TorvinDbContext context,
    AnomalyChecker checker,
    RetryPolicy retry,
    ILogger<TransactionAnomalyHandler> logger) : IMessageHandler
{
    public async Task<bool> HandleAsync(ReadOnlyMemory<byte> body, string? messageId, CancellationToken cancellationToken)
    {
        var message = MessageJson.Read<TransactionCompleted>(body, messageId, logger);
        if (message is null)
        {
            return false;
        }

        return await retry.RunAsync(messageId, "Detekcija anomalije", ct =>
        {
            // Dvije obrade iste transakcije: drugu odbije unique indeks. Novi pokušaj kreće od stanja u bazi i vidi zapis
            context.ChangeTracker.Clear();
            return checker.CheckAsync(message.TransactionId, message.MessageId, ct);
        }, _ => false, cancellationToken);
    }
}
