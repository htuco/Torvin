using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Torvin.Model.Enums;

namespace Torvin.Services.Database.Entities;

public class ChatMessageConfiguration : IEntityTypeConfiguration<ChatMessage>
{
    public void Configure(EntityTypeBuilder<ChatMessage> builder)
    {
        builder.ToTable(t => t.HasCheckConstraint("CK_ChatMessages_Role", EnumCheckConstraint.Sql<ChatMessageRole>(nameof(ChatMessage.Role))));

        builder.Property(m => m.Content).IsRequired().HasMaxLength(ChatMessage.MaxContentLength);

        builder.HasOne(m => m.Conversation).WithMany(c => c.Messages).HasForeignKey(m => m.ConversationId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}
