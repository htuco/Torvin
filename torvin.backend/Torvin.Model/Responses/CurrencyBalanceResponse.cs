namespace Torvin.Model.Responses;

// Zbir balansa svih mojih kartica u jednoj valuti. Konverzije nema, pa svaka valuta ima svoj red
public sealed record CurrencyBalanceResponse(string CurrencyCode, decimal Total);
