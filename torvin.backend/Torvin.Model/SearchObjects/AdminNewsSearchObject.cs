namespace Torvin.Model.SearchObjects;

// IsPublished: true samo objavljene, false samo zakazane, prazno sve
public sealed class AdminNewsSearchObject : NewsSearchObject
{
    public bool? IsPublished { get; set; }
}
