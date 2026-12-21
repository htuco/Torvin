using QuestPDF.Fluent;
using QuestPDF.Infrastructure;
using Torvin.Services.Notifications;

namespace Torvin.Services.Reports;

// Izvještaj stanja kartica: grupe po statusu i tipu s brojem kartica i balansom po valuti, ukupno po valuti, pa
// kartice istim redom kao grupe
internal sealed class CardReportDocument(CardReport report) : IDocument
{
    public void Compose(IDocumentContainer container) =>
        container.Page(page => ReportLayout.Page(page, report.Header, landscape: false, Content));

    private void Content(IContainer container) =>
        container.Column(column =>
        {
            if (report.Rows.Count == 0)
            {
                column.Item().Text("Nema kartica za izabrane filtere.");
                return;
            }

            column.Item().Text("Grupe po statusu i tipu").FontSize(11).SemiBold();
            column.Item().PaddingTop(6).Table(Groups);
            column.Item().PaddingTop(10).Text(text =>
            {
                text.Span($"Ukupno kartica: {ReportLayout.Count(report.Summary.Count)}").SemiBold();
                foreach (var total in report.Summary.Totals)
                {
                    text.Span($"   ·   {NotificationTemplates.Amount(total.Total, total.CurrencyCode)}").SemiBold();
                }
            });
            column.Item().PaddingTop(20).Text("Kartice").FontSize(11).SemiBold();
            column.Item().PaddingTop(6).Table(Rows);
        });

    private void Groups(TableDescriptor table)
    {
        table.ColumnsDefinition(columns =>
        {
            columns.RelativeColumn(2);
            columns.RelativeColumn(2);
            columns.ConstantColumn(60);
            columns.ConstantColumn(110);
        });

        table.Header(header =>
        {
            ReportLayout.HeaderCell(header.Cell(), "Status");
            ReportLayout.HeaderCell(header.Cell(), "Tip");
            ReportLayout.HeaderCell(header.Cell(), "Broj", alignRight: true);
            ReportLayout.HeaderCell(header.Cell(), "Balans", alignRight: true);
        });

        foreach (var group in report.Summary.Groups)
        {
            ReportLayout.BodyCell(table.Cell()).Text(group.CardStatusName);
            ReportLayout.BodyCell(table.Cell()).Text(group.CardTypeName);
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(ReportLayout.Count(group.Count));
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(NotificationTemplates.Amount(group.Balance, group.CurrencyCode));
        }
    }

    private void Rows(TableDescriptor table)
    {
        table.ColumnsDefinition(columns =>
        {
            columns.RelativeColumn(3);
            columns.ConstantColumn(70);
            columns.RelativeColumn(2);
            columns.RelativeColumn(2);
            columns.ConstantColumn(110);
        });

        table.Header(header =>
        {
            ReportLayout.HeaderCell(header.Cell(), "Vlasnik");
            ReportLayout.HeaderCell(header.Cell(), "Kartica");
            ReportLayout.HeaderCell(header.Cell(), "Tip");
            ReportLayout.HeaderCell(header.Cell(), "Status");
            ReportLayout.HeaderCell(header.Cell(), "Balans", alignRight: true);
        });

        foreach (var row in report.Rows)
        {
            ReportLayout.BodyCell(table.Cell()).Text(row.OwnerName);
            ReportLayout.BodyCell(table.Cell()).Text($"•••• {row.Last4Digits}");
            ReportLayout.BodyCell(table.Cell()).Text(row.TypeName);
            ReportLayout.BodyCell(table.Cell()).Text(row.StatusName);
            ReportLayout.BodyCell(table.Cell(), alignRight: true).Text(NotificationTemplates.Amount(row.Balance, row.CurrencyCode));
        }
    }
}
