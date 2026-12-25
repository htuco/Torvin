namespace Torvin.Model.Messages;

// Kartici je prošao datum isteka. Objavljuje je zakazivač Workera jednom dnevno, i API kad se istekla kartica aktivira
// ili deblokira. Worker iz baze ponovo provjeri datum i status, pa poruka nosi samo karticu
public sealed record CardExpiryDue(
    Guid MessageId,
    int CardId) : IMessage;
