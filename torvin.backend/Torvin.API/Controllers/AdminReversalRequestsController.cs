using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Odluka o zahtjevima za poništenje (prijava §4.1, master-details). Odobravanje knjiži korektivnu transakciju, a
// odbijanje traži obrazloženje. Obje akcije vraćaju osvježen detalj
[ApiController]
[Route("admin/reversal-requests")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminReversalRequestsController(IReversalRequestService reversalRequestService,
    ITransactionService transactionService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<ReversalRequestResponse>> Get([FromQuery] AdminReversalRequestSearchObject search,
        CancellationToken cancellationToken) =>
        reversalRequestService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<ReversalRequestDetailResponse> GetById(int id, CancellationToken cancellationToken) =>
        reversalRequestService.GetByIdAsync(id, cancellationToken);

    [HttpPost("{id:int}/approve")]
    public Task<ReversalRequestDetailResponse> Approve(int id, CancellationToken cancellationToken) =>
        transactionService.ApproveReversalAsync(id, cancellationToken);

    [HttpPost("{id:int}/reject")]
    public Task<ReversalRequestDetailResponse> Reject(int id, ReversalRejectRequest request,
        CancellationToken cancellationToken) =>
        reversalRequestService.RejectAsync(id, request, cancellationToken);
}
