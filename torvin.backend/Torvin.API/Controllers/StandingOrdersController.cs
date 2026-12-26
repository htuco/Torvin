using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Trajni nalozi prijavljenog korisnika. Vlasnik se uzima iz tokena, a tuđi nalog daje 404. Nalog se ne briše nego
// otkazuje, pa historija pokušaja uvijek ostaje
[ApiController]
[Route("standing-orders")]
[Authorize(Roles = AppRoles.User)]
public sealed class StandingOrdersController(IStandingOrderService standingOrderService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<StandingOrderResponse>> Get([FromQuery] StandingOrderSearchObject search,
        CancellationToken cancellationToken) =>
        standingOrderService.GetMineAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<StandingOrderResponse> GetById(int id, CancellationToken cancellationToken) =>
        standingOrderService.GetMineByIdAsync(id, cancellationToken);

    [HttpPost]
    public async Task<IActionResult> Create(StandingOrderInsertRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await standingOrderService.CreateAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    public Task<StandingOrderResponse> Update(int id, StandingOrderUpdateRequest request, CancellationToken cancellationToken) =>
        standingOrderService.UpdateAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/pause")]
    public Task<StandingOrderResponse> Pause(int id, CancellationToken cancellationToken) =>
        standingOrderService.PauseAsync(id, cancellationToken);

    [HttpPost("{id:int}/resume")]
    public Task<StandingOrderResponse> Resume(int id, CancellationToken cancellationToken) =>
        standingOrderService.ResumeAsync(id, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public Task<StandingOrderResponse> Cancel(int id, CancellationToken cancellationToken) =>
        standingOrderService.CancelAsync(id, cancellationToken);

    [HttpGet("{id:int}/executions")]
    public Task<PagedResult<StandingOrderExecutionResponse>> GetExecutions(int id,
        [FromQuery] StandingOrderExecutionSearchObject search, CancellationToken cancellationToken) =>
        standingOrderService.GetMyExecutionsAsync(id, search, cancellationToken);
}
