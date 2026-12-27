using Torvin.Model.Enums;

namespace Torvin.Services.Database.Entities;

public class MoneyRequest : BaseEntity
{
    public int RequesterUserId { get; set; }
    public User RequesterUser { get; set; } = null!;

    public int PayerUserId { get; set; }
    public User PayerUser { get; set; } = null!;

    public decimal Amount { get; set; }

    public int CurrencyId { get; set; }
    public Currency Currency { get; set; } = null!;

    public string? Note { get; set; }
    public MoneyRequestStatus Status { get; set; } = MoneyRequestStatus.Pending;

    // Kad je platilac prihvatio ili odbio zahtjev. Otkazivanje ga ne mijenja, a vrijeme otkazivanja je u audit tragu
    public DateTime? RespondedAt { get; set; }

    // Obavezan kad platilac odbije zahtjev
    public string? RejectionReason { get; set; }

    // Postavljen samo kad je otkazao administrator
    public string? CancellationReason { get; set; }

    public int? TransactionId { get; set; }
    public Transaction? Transaction { get; set; }
}
