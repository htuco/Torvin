using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Nadzor zahtjeva za novac između korisnika (prijava §4.1). Zahtjevom upravljaju njegovi učesnici, a admin ga može samo
// otkazati uz razlog (upute §7)
[ApiController]
[Route("admin/money-requests")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminMoneyRequestsController(IMoneyRequestService moneyRequestService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AdminMoneyRequestResponse>> Get([FromQuery] AdminMoneyRequestSearchObject search,
        CancellationToken cancellationToken) =>
        moneyRequestService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<AdminMoneyRequestResponse> GetById(int id, CancellationToken cancellationToken) =>
        moneyRequestService.GetByIdAsync(id, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public Task<AdminMoneyRequestResponse> Cancel(int id, AdminCancelRequest request, CancellationToken cancellationToken) =>
        moneyRequestService.CancelByAdminAsync(id, request, cancellationToken);
}
