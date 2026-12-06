using Torvin.Model.Enums;

namespace Torvin.Model.Messages;

// Admin je odlučio o zahtjevu za poništenje: NewStatus je Approved ili Rejected. Worker iz baze čita strane, iznos,
// broj reference i obrazloženje, pa poruka nosi samo zahtjev i odluku. Otkazivanje korisnika ne šalje ovu poruku
public sealed record ReversalDecided(
    Guid MessageId,
    int ReversalRequestId,
    ReversalRequestStatus NewStatus) : IMessage;
