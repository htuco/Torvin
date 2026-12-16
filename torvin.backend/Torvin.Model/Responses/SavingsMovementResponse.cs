using Torvin.Model.Enums;

namespace Torvin.Model.Responses;

// Jedna uplata ili povlačenje: kartica (samo zadnje 4 cifre i naziv) i iznos
public sealed record SavingsMovementResponse(
    int Id,
    SavingsMovementType Type,
    decimal Amount,
    int CardId,
    string? CardName,
    string CardLast4,
    DateTime CreatedAt) : IHasId;
