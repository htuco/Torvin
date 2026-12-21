namespace Torvin.Model.SearchObjects;

// Achieved: true samo dostignuti, false samo aktivni (još nedostignuti). Fts traži po nazivu
public class SavingsGoalSearchObject : BaseSearchObject
{
    public bool? Achieved { get; set; }
}
