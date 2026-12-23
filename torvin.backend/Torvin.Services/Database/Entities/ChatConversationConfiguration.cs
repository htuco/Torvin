using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Torvin.Services.Database.Entities;

public class ChatConversationConfiguration : IEntityTypeConfiguration<ChatConversation>
{
    public void Configure(EntityTypeBuilder<ChatConversation> builder)
    {
        builder.HasOne(c => c.User).WithMany().HasForeignKey(c => c.UserId).OnDelete(DeleteBehavior.Restrict);

        // Najviše jedan aktivan razgovor po korisniku, i kad stignu dva istovremena pitanja
        builder.HasIndex(c => c.UserId).IsUnique().HasFilter("[ClosedAt] IS NULL");
    }
}
