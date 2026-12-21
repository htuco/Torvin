namespace Torvin.Model.SearchObjects;

// UserId je vlasnik naloga. Admin pretraga traži i po imenu vlasnika
public sealed class AdminStandingOrderSearchObject : StandingOrderSearchObject
{
    public int? UserId { get; set; }
}
