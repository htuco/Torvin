using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Torvin.Model.Enums;

namespace Torvin.Services.Database.Entities;

public class StandingOrderConfiguration : IEntityTypeConfiguration<StandingOrder>
{
    public void Configure(EntityTypeBuilder<StandingOrder> builder)
    {
        builder.ToTable(t =>
        {
            t.HasCheckConstraint("CK_StandingOrders_Amount", "[Amount] > 0");
            t.HasCheckConstraint("CK_StandingOrders_Frequency", EnumCheckConstraint.Sql<StandingOrderFrequency>(nameof(StandingOrder.Frequency)));
            t.HasCheckConstraint("CK_StandingOrders_Status", EnumCheckConstraint.Sql<StandingOrderStatus>(nameof(StandingOrder.Status)));
        });

        builder.Property(o => o.Amount).HasPrecision(19, 4);
        builder.Property(o => o.Note).HasMaxLength(200);
        builder.Property(o => o.CancellationReason).HasMaxLength(200);

        // Nalog mijenjaju korisnik (izmjena, pauza, otkazivanje), blokiranje kartice i Worker pri izvršenju. Upis uspijeva
        // samo ako niko u međuvremenu nije promijenio status ni termin, pa drugi od dva istovremena upisa dobije konflikt.
        // Termin je token jer uspješno izvršenje mijenja samo njega: izmjena pročitana prije izvršenja bi inače vratila
        // već plaćen termin i isti dan bio bi plaćen dvaput
        builder.Property(o => o.Status).IsConcurrencyToken();
        builder.Property(o => o.NextExecutionAt).IsConcurrencyToken();

        builder.HasOne(o => o.User).WithMany().HasForeignKey(o => o.UserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(o => o.SourceCard).WithMany().HasForeignKey(o => o.SourceCardId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(o => o.RecipientUser).WithMany().HasForeignKey(o => o.RecipientUserId).OnDelete(DeleteBehavior.Restrict);
    }
}
