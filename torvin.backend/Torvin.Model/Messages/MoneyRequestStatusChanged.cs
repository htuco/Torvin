using Torvin.Model.Enums;

namespace Torvin.Model.Messages;

// Novi zahtjev za novac (OldStatus je null) ili prelaz u Accepted, Rejected ili Cancelled. Worker iz baze čita strane,
// iznos i razlog (odbijanja, ili otkazivanja kad otkaže admin), pa poruka nosi samo ono što se iz baze poslije ne vidi: koji prelaz se desio. Plaćanje ne
// šalje ovu poruku, jer obje strane obavještava TransactionCompleted
public sealed record MoneyRequestStatusChanged(
    Guid MessageId,
    int MoneyRequestId,
    MoneyRequestStatus? OldStatus,
    MoneyRequestStatus NewStatus) : IMessage;
