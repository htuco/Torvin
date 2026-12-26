using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

public class StandingOrderExecutionSearchObject : BaseSearchObject
{
    public StandingOrderExecutionStatus? Status { get; set; }
}
