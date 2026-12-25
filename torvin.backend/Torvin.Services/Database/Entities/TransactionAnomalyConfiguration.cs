using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Torvin.Model.Enums;
using Torvin.Model.Requests;

namespace Torvin.Services.Database.Entities;

public class TransactionAnomalyConfiguration : IEntityTypeConfiguration<TransactionAnomaly>
{
    public void Configure(EntityTypeBuilder<TransactionAnomaly> builder)
    {
        builder.ToTable(t => t.HasCheckConstraint("CK_TransactionAnomalies_ReviewOutcome",
            EnumCheckConstraint.Sql<AnomalyReviewOutcome>(nameof(TransactionAnomaly.ReviewOutcome))));

        builder.Property(a => a.Score).HasPrecision(5, 2);
        builder.Property(a => a.AmountScore).HasPrecision(5, 2);
        builder.Property(a => a.FrequencyScore).HasPrecision(5, 2);
        builder.Property(a => a.TimeScore).HasPrecision(5, 2);
        builder.Property(a => a.RecipientScore).HasPrecision(5, 2);

        builder.Property(a => a.ReviewNote).HasMaxLength(AnomalyReviewRequest.NoteMaxLength);

        // Dva admina istovremeno: upis uspijeva samo dok ishoda nema, pa drugi dobije konflikt
        builder.Property(a => a.ReviewOutcome).IsConcurrencyToken();

        builder.HasOne(a => a.Transaction).WithOne().HasForeignKey<TransactionAnomaly>(a => a.TransactionId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(a => a.ReviewedByUser).WithMany().HasForeignKey(a => a.ReviewedByUserId).OnDelete(DeleteBehavior.Restrict);
    }
}
