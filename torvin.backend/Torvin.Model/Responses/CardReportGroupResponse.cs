namespace Torvin.Model.Responses;

// Jedan red zbirova izvještaja stanja kartica: status, tip i valuta, broj kartica i zbir balansa
public sealed record CardReportGroupResponse(
    string CardStatusName,
    string CardTypeName,
    string CurrencyCode,
    int Count,
    decimal Balance);
