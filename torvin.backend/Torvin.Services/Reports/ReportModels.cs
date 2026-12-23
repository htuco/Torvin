using Torvin.Model.Responses;

namespace Torvin.Services.Reports;

// Zaglavlje svakog izvještaja: naziv, parametri kao čitljiv tekst, lokalno vrijeme generisanja i ko ga je napravio
internal sealed record ReportHeader(string Title, IReadOnlyList<string> Parameters, DateTime GeneratedAtLocal,
    string GeneratedBy);

// Red izvještaja transakcija: samo kolone koje PDF prikazuje
internal sealed record TransactionReportRow(DateTime CreatedAt, string ReferenceNumber, string SenderName,
    string ReceiverName, string TypeName, string StatusName, decimal Amount, string CurrencyCode);

internal sealed record TransactionReport(ReportHeader Header, TransactionReportSummaryResponse Summary,
    IReadOnlyList<TransactionReportRow> Rows);

// Red izvještaja stanja kartica. Od broja kartice samo zadnje 4 cifre, kao svuda
internal sealed record CardReportRow(string OwnerName, string Last4Digits, string TypeName, string StatusName,
    string CurrencyCode, decimal Balance);

internal sealed record CardReport(ReportHeader Header, CardReportSummaryResponse Summary, IReadOnlyList<CardReportRow> Rows);
