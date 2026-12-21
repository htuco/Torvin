namespace Torvin.Model.Messages;

// Trajni nalog je dospio. Objavljuje je zakazivač u Workeru, a izvršava consumer u Workeru. DueAt je NextExecutionAt
// u trenutku objave: nalog se izvršava samo ako ga i dalje ima, pa duplikat ili zastarjela poruka ne radi ništa
public sealed record StandingOrderDue(
    Guid MessageId,
    int StandingOrderId,
    DateTime DueAt) : IMessage;
