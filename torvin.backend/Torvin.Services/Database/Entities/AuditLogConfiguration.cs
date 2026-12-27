using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Torvin.Services.Database.Entities;

public class AuditLogConfiguration : IEntityTypeConfiguration<AuditLog>
{
    public void Configure(EntityTypeBuilder<AuditLog> builder)
    {
        builder.Property(a => a.Action).IsRequired().HasMaxLength(50);
        builder.Property(a => a.EntityType).IsRequired().HasMaxLength(50);
        // Opis uz tekst akcije nosi i cijeli razlog, a on može imati do 500 znakova
        builder.Property(a => a.Description).HasMaxLength(1000);
        builder.Property(a => a.CorrelationId).HasMaxLength(64);

        // Admin lista filtrira po entitetu, akciji i periodu, a admin blokada kartice čita po entitetu
        builder.HasIndex(a => new { a.EntityType, a.EntityId });
        builder.HasIndex(a => a.Action);
        builder.HasIndex(a => a.CreatedAt);

        builder.HasOne(a => a.ActorUser).WithMany().HasForeignKey(a => a.ActorUserId).OnDelete(DeleteBehavior.Restrict);
    }
}
