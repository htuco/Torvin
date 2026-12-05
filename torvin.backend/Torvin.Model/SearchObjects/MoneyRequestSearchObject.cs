using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

// Direction: Sent su zahtjevi koje sam poslao, Received oni u kojima se novac traži od mene, bez njega oboje. Fts traži
// po poruci i imenu druge strane. Period ide po lokalnom danu kao u TransactionSearchObject: početak prvog dana
// (uključivo) i početak dana poslije zadnjeg (isključivo)
public class MoneyRequestSearchObject : BaseSearchObject
{
    public TransactionDirection? Direction { get; set; }

    public MoneyRequestStatus? Status { get; set; }

    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }
}
