namespace Torvin.Model.Responses;

// Pregled izvoda prije preuzimanja. Saldo je priliv minus odliv, a krajnje stanje je početno plus saldo
public sealed record StatementPreviewResponse(
    int Count,
    string CurrencyCode,
    decimal Incoming,
    decimal Outgoing,
    decimal Net,
    decimal OpeningBalance,
    decimal ClosingBalance);
