namespace Torvin.Model.Messages;

// Objavi je došlo vrijeme objave. Objavljuje je zakazivač u Workeru, a consumer u Workeru piše notifikacije. Naslov i
// primaoce čita iz baze, pa poruka nosi samo objavu
public sealed record NewsPublished(
    Guid MessageId,
    int NewsId) : IMessage;
