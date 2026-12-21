namespace Torvin.Model.SearchObjects;

// Admin gleda transakciju spolja, pa UserId i CardId hvataju bilo koju stranu (pošiljaoca ili primaoca). Fts traži po
// broju reference, napomeni i imenu obje strane. Period se šalje kao kod korisničke historije: početak prvog dana
// (uključivo) i početak dana poslije zadnjeg (isključivo), s vremenskom zonom
public sealed class AdminTransactionSearchObject : BaseSearchObject
{
    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }

    public int? TransactionTypeId { get; set; }

    public int? TransactionStatusId { get; set; }

    public int? UserId { get; set; }

    public int? CardId { get; set; }

    public decimal? AmountFrom { get; set; }

    public decimal? AmountTo { get; set; }
}
