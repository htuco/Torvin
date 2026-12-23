namespace Torvin.Services.Database.Entities;

public class ChatConversation : BaseEntity
{
    public int UserId { get; set; }
    public User User { get; set; } = null!;

    // Prazno dok je razgovor aktivan. Novi razgovor zatvara stari, a poruke ostaju u bazi
    public DateTime? ClosedAt { get; set; }

    public ICollection<ChatMessage> Messages { get; set; } = [];
}
