using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.SearchObjects;

// Admin pregled anomalija. Bez IsAnomaly se vraćaju samo transakcije označene kao anomalija, a false vraća i one ispod
// praga. MinScore je najmanji skor (0–1). UserId je pošiljalac. Period je kao kod historije transakcija: početak prvog
// dana (uključivo) i početak dana poslije zadnjeg (isključivo), s vremenskom zonom. Fts traži po imenu pošiljaoca i
// broju reference
public sealed class AnomalySearchObject : BaseSearchObject
{
    public bool IsAnomaly { get; set; } = true;

    [Range(0d, 1d, ErrorMessage = "Najmanji skor mora biti između 0 i 1.")]
    public decimal? MinScore { get; set; }

    public int? UserId { get; set; }

    public DateTimeOffset? DateFrom { get; set; }

    public DateTimeOffset? DateTo { get; set; }
}
