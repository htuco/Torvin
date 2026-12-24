using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Reports;

namespace Torvin.API.Controllers;

// PDF izvod prijavljenog korisnika. Vlasnik se uzima iz tokena, a tuđa kartica daje 404
[ApiController]
[Route("statements")]
[Authorize(Roles = AppRoles.User)]
public sealed class StatementsController(IReportService reportService) : ControllerBase
{
    [HttpGet("preview")]
    public Task<StatementPreviewResponse> Preview([FromQuery] StatementSearchObject search,
        CancellationToken cancellationToken) =>
        reportService.GetStatementPreviewAsync(search, cancellationToken);

    [HttpGet("pdf")]
    public async Task<FileContentResult> Pdf([FromQuery] StatementSearchObject search,
        CancellationToken cancellationToken)
    {
        var report = await reportService.GetStatementPdfAsync(search, cancellationToken);
        return File(report.Content, "application/pdf", report.FileName);
    }
}
