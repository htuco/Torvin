namespace Torvin.Model.SearchObjects;

// UserId je podnosilac. Admin pretraga traži i po imenu, prezimenu i korisničkom imenu podnosioca
public sealed class AdminReversalRequestSearchObject : ReversalRequestSearchObject
{
    public int? UserId { get; set; }
}
