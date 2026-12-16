using Torvin.Model.Validation;

namespace Torvin.Model.Requests;

// Mijenja se samo limit. Druga kategorija ili mjesec je drugi budžet
public sealed class BudgetUpdateRequest
{
    [MoneyAmount]
    public decimal LimitAmount { get; set; }
}
