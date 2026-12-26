using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Nadzor trajnih naloga (prijava §6.8): svi nalozi s filterima i historija pokušaja. Nalogom upravlja
// njegov vlasnik, a admin ga može samo otkazati uz razlog (upute §7)
[ApiController]
[Route("admin/standing-orders")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminStandingOrdersController(IStandingOrderService standingOrderService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<StandingOrderResponse>> Get([FromQuery] AdminStandingOrderSearchObject search,
        CancellationToken cancellationToken) =>
        standingOrderService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<StandingOrderResponse> GetById(int id, CancellationToken cancellationToken) =>
        standingOrderService.GetByIdAsync(id, cancellationToken);

    [HttpGet("{id:int}/executions")]
    public Task<PagedResult<StandingOrderExecutionResponse>> GetExecutions(int id,
        [FromQuery] StandingOrderExecutionSearchObject search, CancellationToken cancellationToken) =>
        standingOrderService.GetExecutionsAsync(id, search, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public Task<StandingOrderResponse> Cancel(int id, AdminCancelRequest request, CancellationToken cancellationToken) =>
        standingOrderService.CancelByAdminAsync(id, request, cancellationToken);
}
