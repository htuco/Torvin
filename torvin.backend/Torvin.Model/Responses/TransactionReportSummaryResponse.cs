namespace Torvin.Model.Responses;

// Pregled izvještaja transakcija prije generisanja PDF-a: broj stavki, zbirovi po tipu i statusu i ukupno po valuti
// (kursa nema). PDF se može napraviti samo kad Count nije veći od MaxRows
public sealed record TransactionReportSummaryResponse(
    int Count,
    int MaxRows,
    IReadOnlyList<TransactionReportGroupResponse> Groups,
    IReadOnlyList<CurrencyBalanceResponse> Totals);
