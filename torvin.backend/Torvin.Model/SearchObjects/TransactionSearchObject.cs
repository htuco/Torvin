using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

// Fts traži po napomeni, broju reference i imenu druge strane, a CardId je moja kartica. Period su trenuci s
// vremenskom zonom (2026-12-04T00:00:00+01:00), jer je dan korisnika lokalni: klijent šalje početak prvog dana
// (uključivo) i početak dana poslije zadnjeg (isključivo)
public class TransactionSearchObject : BaseSearchObject
{
    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }

    public int? TransactionTypeId { get; set; }

    public int? TransactionStatusId { get; set; }

    public int? CardId { get; set; }

    public decimal? AmountFrom { get; set; }

    public decimal? AmountTo { get; set; }

    public TransactionDirection? Direction { get; set; }
}
