using Torvin.Model.Enums;
using Torvin.Services.Database.Entities;

namespace Torvin.Services.Notifications;

// Notifikacija prije upisa: kome, kojeg tipa, tekst i zapis na koji se odnosi
public sealed record NotificationDraft(int UserId, NotificationType Type, string Title, string Message, int? RelatedEntityId)
{
    // Poruka iz koje je notifikacija nastala ide uz nju, pa ista poruka ne pravi dvije. Null kad idempotentnost čuva
    // stanje entiteta, a poruku dijeli i drugi consumer (budžet i notifikacije o prenosu čitaju isti TransactionCompleted)
    public Notification ToNotification(Guid? sourceMessageId) => new()
    {
        UserId = UserId,
        Type = Type,
        Title = Title,
        Message = Message,
        RelatedEntityId = RelatedEntityId,
        SourceMessageId = sourceMessageId,
    };
}
