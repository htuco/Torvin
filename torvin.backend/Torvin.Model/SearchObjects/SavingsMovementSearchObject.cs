using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

public class SavingsMovementSearchObject : BaseSearchObject
{
    public SavingsMovementType? Type { get; set; }
}
