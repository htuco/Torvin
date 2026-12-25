namespace Torvin.Model.Messages;

// Administrator je otkazao trajni nalog. Worker iz baze čita vlasnika, iznos i razlog. Kad nalog otkaže vlasnik, poruke
// nema, jer on za to zna
public sealed record StandingOrderCancelled(
    Guid MessageId,
    int StandingOrderId) : IMessage;
