namespace Torvin.Model.Requests;

// Kategorija moje poslane transakcije. Null je uklanja
public sealed class TransactionCategoryAssignRequest
{
    public int? TransactionCategoryId { get; set; }
}
