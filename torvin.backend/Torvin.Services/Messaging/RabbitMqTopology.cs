using RabbitMQ.Client;
using Torvin.Model.Messages;

namespace Torvin.Services.Messaging;

// Redove deklarišu i API i Worker, pa nije bitno koji se prvi pokrene. Deklaracija istog reda je idempotentna
public static class RabbitMqTopology
{
    public static Task DeclareEmailQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.Email, QueueNames.EmailDeadLetter, cancellationToken);

    public static Task DeclareCardStatusQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.CardStatus, QueueNames.CardStatusDeadLetter, cancellationToken);

    public static Task DeclareMoneyRequestStatusQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.MoneyRequestStatus, QueueNames.MoneyRequestStatusDeadLetter,
            cancellationToken);

    public static Task DeclareReversalDecidedQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.ReversalDecided, QueueNames.ReversalDecidedDeadLetter,
            cancellationToken);

    public static Task DeclareCardExpiryDueQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.CardExpiryDue, QueueNames.CardExpiryDueDeadLetter, cancellationToken);

    public static Task DeclareStandingOrderDueQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.StandingOrderDue, QueueNames.StandingOrderDueDeadLetter,
            cancellationToken);

    public static Task DeclareStandingOrderCancelledQueuesAsync(IChannel channel,
        CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.StandingOrderCancelled, QueueNames.StandingOrderCancelledDeadLetter,
            cancellationToken);

    public static Task DeclareSavingsGoalReachedQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.SavingsGoalReached, QueueNames.SavingsGoalReachedDeadLetter,
            cancellationToken);

    public static Task DeclareNewsPublishedQueuesAsync(IChannel channel, CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.NewsPublished, QueueNames.NewsPublishedDeadLetter, cancellationToken);

    public static Task DeclareTransactionCategorizedQueuesAsync(IChannel channel,
        CancellationToken cancellationToken = default) =>
        DeclareWithDeadLetterAsync(channel, QueueNames.TransactionCategorized, QueueNames.TransactionCategorizedDeadLetter,
            cancellationToken);

    // Exchange i redovi koji čitaju svaku knjiženu transakciju: notifikacije, budžet i anomalije
    public static async Task DeclareTransactionCompletedAsync(IChannel channel, CancellationToken cancellationToken = default)
    {
        await channel.ExchangeDeclareAsync(ExchangeNames.TransactionCompleted, ExchangeType.Fanout, durable: true,
            autoDelete: false, cancellationToken: cancellationToken);
        await DeclareBoundAsync(channel, QueueNames.TransactionNotifications, QueueNames.TransactionNotificationsDeadLetter,
            cancellationToken);
        await DeclareBoundAsync(channel, QueueNames.TransactionBudget, QueueNames.TransactionBudgetDeadLetter,
            cancellationToken);
        await DeclareBoundAsync(channel, QueueNames.TransactionAnomalies, QueueNames.TransactionAnomaliesDeadLetter,
            cancellationToken);
    }

    private static async Task DeclareBoundAsync(IChannel channel, string queue, string deadLetterQueue,
        CancellationToken cancellationToken)
    {
        await DeclareWithDeadLetterAsync(channel, queue, deadLetterQueue, cancellationToken);
        await channel.QueueBindAsync(queue, ExchangeNames.TransactionCompleted, routingKey: "",
            cancellationToken: cancellationToken);
    }

    private static async Task DeclareWithDeadLetterAsync(IChannel channel, string queue, string deadLetterQueue,
        CancellationToken cancellationToken)
    {
        await channel.QueueDeclareAsync(deadLetterQueue, durable: true, exclusive: false, autoDelete: false,
            cancellationToken: cancellationToken);

        // Odbijena poruka (nack bez vraćanja u red) ide preko default exchangea u red neisporučenih
        var arguments = new Dictionary<string, object?>
        {
            ["x-dead-letter-exchange"] = "",
            ["x-dead-letter-routing-key"] = deadLetterQueue,
        };
        await channel.QueueDeclareAsync(queue, durable: true, exclusive: false, autoDelete: false,
            arguments: arguments, cancellationToken: cancellationToken);
    }
}
