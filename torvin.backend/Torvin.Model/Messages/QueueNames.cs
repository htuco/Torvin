namespace Torvin.Model.Messages;

public static class QueueNames
{
    public const string Email = "email";

    // Poruke koje Worker nije uspio obraditi ni poslije svih pokušaja
    public const string EmailDeadLetter = "email.dlq";

    // Promjene statusa kartice. Worker iz njih piše notifikaciju vlasniku (CardStatusChangedConsumer)
    public const string CardStatus = "card-status";
    public const string CardStatusDeadLetter = "card-status.dlq";

    // Kartice kojima je prošao datum isteka. Zakazivač Workera ih objavljuje jednom dnevno, a Worker im mijenja status
    // (CardExpiryDueConsumer)
    public const string CardExpiryDue = "card-expiry-due";
    public const string CardExpiryDueDeadLetter = "card-expiry-due.dlq";

    // Novi zahtjevi za novac i njihovi prelazi. Worker iz njih piše notifikaciju drugoj strani
    // (MoneyRequestStatusChangedConsumer)
    public const string MoneyRequestStatus = "money-request-status";
    public const string MoneyRequestStatusDeadLetter = "money-request-status.dlq";

    // Odluke admina o zahtjevima za poništenje. Worker iz njih piše notifikacije podnosiocu i primaocu originala
    // (ReversalDecidedConsumer)
    public const string ReversalDecided = "reversal-decided";
    public const string ReversalDecidedDeadLetter = "reversal-decided.dlq";

    // Dospjeli trajni nalozi. Zakazivač Workera ih objavljuje, a Worker izvršava prenos (StandingOrderDueConsumer)
    public const string StandingOrderDue = "standing-order-due";
    public const string StandingOrderDueDeadLetter = "standing-order-due.dlq";

    // Trajni nalozi koje je otkazao administrator. Worker iz njih piše notifikaciju vlasniku
    // (StandingOrderCancelledConsumer)
    public const string StandingOrderCancelled = "standing-order-cancelled";
    public const string StandingOrderCancelledDeadLetter = "standing-order-cancelled.dlq";

    // Prvi put dostignut cilj štednje. Worker iz njih piše notifikaciju vlasniku (SavingsGoalReachedConsumer)
    public const string SavingsGoalReached = "savings-goal-reached";
    public const string SavingsGoalReachedDeadLetter = "savings-goal-reached.dlq";

    // Red notifikacija vezan za exchange TransactionCompleted. Worker iz njega piše notifikacije učesnicima
    // (TransactionCompletedConsumer)
    public const string TransactionNotifications = "transaction-completed.notifications";
    public const string TransactionNotificationsDeadLetter = "transaction-completed.notifications.dlq";

    // Red budžeta vezan za isti exchange. Worker iz njega provjerava budžet pošiljaoca (TransactionBudgetConsumer)
    public const string TransactionBudget = "transaction-completed.budget";
    public const string TransactionBudgetDeadLetter = "transaction-completed.budget.dlq";

    // Red anomalija vezan za isti exchange. Worker iz njega računa skor anomalije (TransactionAnomalyConsumer)
    public const string TransactionAnomalies = "transaction-completed.anomalies";
    public const string TransactionAnomaliesDeadLetter = "transaction-completed.anomalies.dlq";

    // Kategorija dodijeljena poslije prenosa. Worker ponovo provjerava budžet (TransactionCategorizedConsumer)
    public const string TransactionCategorized = "transaction-categorized";
    public const string TransactionCategorizedDeadLetter = "transaction-categorized.dlq";

    // Objave kojima je došlo vrijeme objave. Zakazivač Workera ih objavljuje, a Worker piše notifikacije svim aktivnim
    // korisnicima (NewsPublishedConsumer)
    public const string NewsPublished = "news-published";
    public const string NewsPublishedDeadLetter = "news-published.dlq";
}
