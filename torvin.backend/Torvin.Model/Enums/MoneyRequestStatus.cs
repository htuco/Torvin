namespace Torvin.Model.Enums;

// Prelaze određuje MoneyRequestStateMachine. Plaćen, odbijen i otkazan zahtjev su konačni
public enum MoneyRequestStatus
{
    Pending = 1,
    Accepted = 2,
    Rejected = 3,
    Paid = 4,
    Cancelled = 5,
}
