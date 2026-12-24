using QuestPDF.Fluent;
using QuestPDF.Infrastructure;
using Torvin.Services.Notifications;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Reports;

// Izvod: zbirovi s početnim i krajnjim stanjem, pa stavke od najstarije, sa stanjem poslije svake. Položeno A4, kao
// izvještaj transakcija
internal sealed class StatementDocument(Statement statement) : IDocument
{
    public void Compose(IDocumentContainer container) =>
        container.Page(page => ReportLayout.Page(page, statement.Header, landscape: true, Content));

    private string Amount(decimal value) => NotificationTemplates.Amount(value, statement.Summary.CurrencyCode);

    private void Content(IContainer container) =>
        container.Column(column =>
        {
            column.Item().Table(Summary);
            if (statement.Rows.Count == 0)
            {
                column.Item().PaddingTop(16).Text("Nema stavki za izabrani period.");
                return;
            }

            column.Item().PaddingTop(16).Table(Rows);
        });

    private void Summary(TableDescriptor table)
    {
        var summary = statement.Summary;
        (string Label, string Value)[] cells =
        [
            ("Početno stanje", Amount(summary.OpeningBalance)),
            ("Priliv", Amount(summary.Incoming)),
            ("Odliv", Amount(summary.Outgoing)),
            ("Saldo", Amount(summary.Net)),
            ("Krajnje stanje", Amount(summary.ClosingBalance)),
            ("Broj stavki", ReportLayout.Count(summary.Count)),
        ];

        table.ColumnsDefinition(columns =>
        {
            foreach (var _ in cells)
            {
                columns.RelativeColumn();
            }
        });

        foreach (var cell in cells)
        {
            ReportLayout.HeaderCell(table.Cell(), cell.Label);
        }

        foreach (var cell in cells)
        {
            ReportLayout.BodyCell(table.Cell()).Text(cell.Value);
        }
    }

    private void Rows(TableDescriptor table)
    {
        table.ColumnsDefinition(columns =>
        {
            columns.ConstantColumn(94);
            columns.ConstantColumn(110);
            columns.RelativeColumn(3);
            columns.RelativeColumn(2);
            columns.ConstantColumn(90);
            columns.ConstantColumn(90);
        });

        table.Header(header =>
        {
            ReportLayout.HeaderCell(header.Cell(), "Datum");
            ReportLayout.HeaderCell(header.Cell(), "Referenca");
            ReportLayout.HeaderCell(header.Cell(), "Opis");
            ReportLayout.HeaderCell(header.Cell(), "Tip");
            ReportLayout.HeaderCell(header.Cell(), "Iznos", alignRight: true);
            ReportLayout.HeaderCell(header.Cell(), "Stanje", alignRight: true);
        });

        foreach (var row in statement.Rows)
        {
            var local = TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(row.CreatedAt, DateTimeKind.Utc),
                NextRunCalculator.Zone);
            ReportLayout.BodyCell(table.Cell()).Text(ReportLayout.DateTime(local));
            ReportLayout.BodyCell(table.Cell()).Text(row.ReferenceNumber ?? "—");
            ReportLayout.BodyCell(table.Cell()).Text(row.Description);
            ReportLayout.BodyCell(table.Cell()).Text(row.TypeName);
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(Amount(row.Amount));
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(Amount(row.BalanceAfter));
        }
    }
}
