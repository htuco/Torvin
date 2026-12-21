namespace Torvin.Model.Responses;

// Jedan red zbirova izvještaja transakcija: tip, status i valuta, broj transakcija i zbir iznosa
public sealed record TransactionReportGroupResponse(
    string TransactionTypeName,
    string TransactionStatusName,
    string CurrencyCode,
    int Count,
    decimal Amount);
