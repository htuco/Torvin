namespace Torvin.Model.Responses;

// Pregled izvještaja stanja kartica prije generisanja PDF-a: broj kartica, grupe po statusu i tipu i ukupan balans po
// valuti (kursa nema). PDF se može napraviti samo kad Count nije veći od MaxRows
public sealed record CardReportSummaryResponse(
    int Count,
    int MaxRows,
    IReadOnlyList<CardReportGroupResponse> Groups,
    IReadOnlyList<CurrencyBalanceResponse> Totals);
