using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

// Admin lista korisnika. Fts traži po imenu, prezimenu, korisničkom imenu i emailu
public sealed class UserSearchObject : BaseSearchObject
{
    public UserStatus? Status { get; set; }
}
