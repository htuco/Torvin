using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Zahtjevi za poništenje koje je podnio prijavljeni korisnik. Podnošenje je na transakciji (transactions/{id}), a tuđi
// zahtjev daje 404
[ApiController]
[Route("reversal-requests")]
[Authorize(Roles = AppRoles.User)]
public sealed class ReversalRequestsController(IReversalRequestService reversalRequestService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<ReversalRequestResponse>> Get([FromQuery] ReversalRequestSearchObject search,
        CancellationToken cancellationToken) =>
        reversalRequestService.GetMineAsync(search, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public Task<ReversalRequestResponse> Cancel(int id, CancellationToken cancellationToken) =>
        reversalRequestService.CancelAsync(id, cancellationToken);
}
