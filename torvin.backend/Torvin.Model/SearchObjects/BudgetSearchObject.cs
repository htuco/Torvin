using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.SearchObjects;

// Month je "yyyy-MM" (npr. 2026-05). Bez njega se vraća tekući mjesec. Fts traži po nazivu kategorije
public class BudgetSearchObject : BaseSearchObject
{
    public const string MonthFormat = "Mjesec mora biti u obliku GGGG-MM, npr. 2026-05.";

    [RegularExpression(@"^\d{4}-(0[1-9]|1[0-2])$", ErrorMessage = MonthFormat)]
    public string? Month { get; set; }
}
