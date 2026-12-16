using Torvin.Model.Enums;

namespace Torvin.Services.Database.Entities;

public class Budget : BaseEntity, ISoftDeletable
{
    public int UserId { get; set; }
    public User User { get; set; } = null!;

    public int TransactionCategoryId { get; set; }
    public TransactionCategory TransactionCategory { get; set; } = null!;

    public int CurrencyId { get; set; }
    public Currency Currency { get; set; } = null!;

    public int Year { get; set; }
    public int Month { get; set; }
    public decimal LimitAmount { get; set; }

    // Najviša razina za koju je vlasnik već upozoren u ovom mjesecu (null: nijedna). Worker šalje upozorenje samo kad
    // potrošnja pređe u višu razinu, a izmjena limita je briše
    public BudgetState? WarnedState { get; set; }

    public bool IsDeleted { get; set; }
    public DateTime? DeletedAt { get; set; }
}
