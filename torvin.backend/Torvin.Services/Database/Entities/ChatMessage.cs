using Torvin.Model.Enums;

namespace Torvin.Services.Database.Entities;

public class ChatMessage : BaseEntity
{
    public int ConversationId { get; set; }
    public ChatConversation Conversation { get; set; } = null!;

    public ChatMessageRole Role { get; set; }
    public const int MaxContentLength = 4000;

    public string Content { get; set; } = "";

    // JSON lista izvora odgovora asistenta (koji su podaci korisnika korišteni), prazno za pitanje
    public string? Sources { get; set; }
}
