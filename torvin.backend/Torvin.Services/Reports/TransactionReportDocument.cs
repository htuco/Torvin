using QuestPDF.Fluent;
using QuestPDF.Infrastructure;
using Torvin.Services.Notifications;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Reports;

// Izvještaj transakcija: tabela transakcija (zaglavlje kolona se ponavlja na svakoj stranici), pa zbirovi po tipu,
// statusu i valuti i ukupno po valuti. Položeno A4, jer tabela ima sedam kolona
internal sealed class TransactionReportDocument(TransactionReport report) : IDocument
{
    public void Compose(IDocumentContainer container) =>
        container.Page(page => ReportLayout.Page(page, report.Header, landscape: true, Content));

    private void Content(IContainer container) =>
        container.Column(column =>
        {
            if (report.Rows.Count == 0)
            {
                column.Item().Text("Nema transakcija za izabrane filtere.");
                return;
            }

            column.Item().Table(Rows);
            column.Item().PaddingTop(20).Text("Zbirovi").FontSize(11).SemiBold();
            column.Item().PaddingTop(6).Table(Groups);
            column.Item().PaddingTop(10).Text(text =>
            {
                text.Span($"Ukupno transakcija: {ReportLayout.Count(report.Summary.Count)}").SemiBold();
                foreach (var total in report.Summary.Totals)
                {
                    text.Span($"   ·   {NotificationTemplates.Amount(total.Total, total.CurrencyCode)}").SemiBold();
                }
            });
        });

    private void Rows(TableDescriptor table)
    {
        table.ColumnsDefinition(columns =>
        {
            columns.ConstantColumn(94);
            columns.ConstantColumn(110);
            columns.RelativeColumn(3);
            columns.RelativeColumn(3);
            columns.RelativeColumn(2);
            columns.RelativeColumn(2);
            columns.ConstantColumn(90);
        });

        table.Header(header =>
        {
            ReportLayout.HeaderCell(header.Cell(), "Datum");
            ReportLayout.HeaderCell(header.Cell(), "Referenca");
            ReportLayout.HeaderCell(header.Cell(), "Pošiljalac");
            ReportLayout.HeaderCell(header.Cell(), "Primalac");
            ReportLayout.HeaderCell(header.Cell(), "Tip");
            ReportLayout.HeaderCell(header.Cell(), "Status");
            ReportLayout.HeaderCell(header.Cell(), "Iznos", alignRight: true);
        });

        foreach (var row in report.Rows)
        {
            var local = TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(row.CreatedAt, DateTimeKind.Utc),
                NextRunCalculator.Zone);
            ReportLayout.BodyCell(table.Cell()).Text(ReportLayout.DateTime(local));
            ReportLayout.BodyCell(table.Cell()).Text(row.ReferenceNumber);
            ReportLayout.BodyCell(table.Cell()).Text(row.SenderName);
            ReportLayout.BodyCell(table.Cell()).Text(row.ReceiverName);
            ReportLayout.BodyCell(table.Cell()).Text(row.TypeName);
            ReportLayout.BodyCell(table.Cell()).Text(row.StatusName);
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(NotificationTemplates.Amount(row.Amount, row.CurrencyCode));
        }
    }

    private void Groups(TableDescriptor table)
    {
        table.ColumnsDefinition(columns =>
        {
            columns.RelativeColumn(2);
            columns.RelativeColumn(2);
            columns.ConstantColumn(70);
            columns.ConstantColumn(110);
        });

        table.Header(header =>
        {
            ReportLayout.HeaderCell(header.Cell(), "Tip");
            ReportLayout.HeaderCell(header.Cell(), "Status");
            ReportLayout.HeaderCell(header.Cell(), "Broj", alignRight: true);
            ReportLayout.HeaderCell(header.Cell(), "Iznos", alignRight: true);
        });

        foreach (var group in report.Summary.Groups)
        {
            ReportLayout.BodyCell(table.Cell()).Text(group.TransactionTypeName);
            ReportLayout.BodyCell(table.Cell()).Text(group.TransactionStatusName);
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(ReportLayout.Count(group.Count));
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(NotificationTemplates.Amount(group.Amount, group.CurrencyCode));
        }
    }
}
