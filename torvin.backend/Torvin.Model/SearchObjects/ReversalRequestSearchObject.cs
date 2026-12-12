using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

// TransactionId daje zahtjeve jedne transakcije (status poništenja u detaljima transakcije). Fts traži po broju
// reference i razlogu. Period ide po lokalnom danu kao u TransactionSearchObject: početak prvog dana (uključivo) i
// početak dana poslije zadnjeg (isključivo)
public class ReversalRequestSearchObject : BaseSearchObject
{
    public ReversalRequestStatus? Status { get; set; }

    public int? TransactionId { get; set; }

    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }
}
