using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.SearchObjects;

// Fts traži po opisu i imenu aktera. Akter je korisnik koji je akciju izvršio. Period se šalje kao kod historije
// transakcija: početak prvog dana (uključivo) i početak dana poslije zadnjeg (isključivo), s vremenskom zonom
public sealed class AuditLogSearchObject : BaseSearchObject
{
    [MaxLength(50, ErrorMessage = "Akcija može imati najviše 50 znakova.")]
    public string? Action { get; set; }

    public int? ActorUserId { get; set; }

    [MaxLength(50, ErrorMessage = "Vrsta entiteta može imati najviše 50 znakova.")]
    public string? EntityType { get; set; }

    public int? EntityId { get; set; }

    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }
}
