using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Reports;

namespace Torvin.API.Controllers;

// Dva PDF izvještaja (upute §2, prijava §4.1): pregled zbirova prije generisanja i sam PDF. Filteri su isti kao u admin
// listama transakcija i kartica, pa desktop pravi "PDF za prikazani skup" istim parametrima
[ApiController]
[Route("admin/reports")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminReportsController(IReportService reportService) : ControllerBase
{
    private const string PdfContentType = "application/pdf";

    [HttpGet("transactions/preview")]
    public Task<TransactionReportSummaryResponse> TransactionsPreview([FromQuery] AdminTransactionSearchObject search,
        CancellationToken cancellationToken) =>
        reportService.GetTransactionSummaryAsync(search, cancellationToken);

    [HttpGet("transactions/pdf")]
    public async Task<FileContentResult> TransactionsPdf([FromQuery] AdminTransactionSearchObject search,
        CancellationToken cancellationToken)
    {
        var report = await reportService.GetTransactionPdfAsync(search, cancellationToken);
        return File(report.Content, PdfContentType, report.FileName);
    }

    [HttpGet("cards/preview")]
    public Task<CardReportSummaryResponse> CardsPreview([FromQuery] AdminCardSearchObject search,
        CancellationToken cancellationToken) =>
        reportService.GetCardSummaryAsync(search, cancellationToken);

    [HttpGet("cards/pdf")]
    public async Task<FileContentResult> CardsPdf([FromQuery] AdminCardSearchObject search,
        CancellationToken cancellationToken)
    {
        var report = await reportService.GetCardPdfAsync(search, cancellationToken);
        return File(report.Content, PdfContentType, report.FileName);
    }
}
