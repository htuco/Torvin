namespace Torvin.Model.Messages;

// Pošiljalac je transakciji dodijelio kategoriju poslije prenosa (plaćanje zahtjeva i trajni nalog nastaju bez nje), pa
// Worker ponovo provjerava budžet te kategorije. Kategoriju i iznos čita iz baze
public sealed record TransactionCategorized(
    Guid MessageId,
    int TransactionId) : IMessage;
