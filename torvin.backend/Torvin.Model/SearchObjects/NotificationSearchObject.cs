namespace Torvin.Model.SearchObjects;

// UnreadOnly = true daje samo nepročitane, a bez filtera (ili false) dolaze sve
public class NotificationSearchObject : BaseSearchObject
{
    public bool? UnreadOnly { get; set; }
}
