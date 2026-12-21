using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

// Nadzor zahtjeva za novac: UserId je podnosilac ili platilac, a Fts traži po napomeni i imenu obje strane. Period kao
// u MoneyRequestSearchObject
public sealed class AdminMoneyRequestSearchObject : BaseSearchObject
{
    public MoneyRequestStatus? Status { get; set; }

    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }

    public int? UserId { get; set; }
}
