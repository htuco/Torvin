using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Torvin.Services.Security;

namespace Torvin.Services.Database.Entities;

public class UserConfiguration : IEntityTypeConfiguration<User>
{
    public void Configure(EntityTypeBuilder<User> builder)
    {
        builder.Property(u => u.FirstName).IsRequired().HasMaxLength(50);
        builder.Property(u => u.LastName).IsRequired().HasMaxLength(50);
        builder.Property(u => u.Username).IsRequired().HasMaxLength(50);
        builder.Property(u => u.Email).IsRequired().HasMaxLength(256);
        builder.Property(u => u.PhoneNumber).HasMaxLength(30);
        builder.Property(u => u.ProfileImageContentType).HasMaxLength(50);
        builder.Property(u => u.PhotoKey).HasMaxLength(ProfilePhotoKey.Length).IsUnicode(false);

        // Istovremeni pogrešni pokušaji prijave: upis brojača uspijeva samo ako ga niko nije promijenio u međuvremenu
        builder.Property(u => u.FailedLoginCount).IsConcurrencyToken();

        // Upis započet prije nove lozinke ne smije proći poslije nje, jer bi izdao token nove verzije
        builder.Property(u => u.TokenVersion).IsConcurrencyToken();

        builder.HasIndex(u => u.Username).IsUnique();
        builder.HasIndex(u => u.Email).IsUnique();
        builder.HasIndex(u => u.PhotoKey).IsUnique();

        builder.HasOne(u => u.Role).WithMany().HasForeignKey(u => u.RoleId).OnDelete(DeleteBehavior.Restrict);
    }
}
