using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Notifikacija prijavljenog korisnika. RelatedEntityId je zapis na koji se odnosi, a njegov tip zavisi od Type
public sealed record NotificationResponse(
    int Id,
    NotificationType Type,
    string Title,
    string Message,
    bool IsRead,
    DateTime? ReadAt,
    int? RelatedEntityId,
    DateTime CreatedAt) : IHasId;
