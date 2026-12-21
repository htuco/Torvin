using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Nadzor zahtjeva za novac između korisnika (prijava §4.1). Samo čitanje, jer zahtjevom upravljaju njegovi učesnici
[ApiController]
[Route("admin/money-requests")]
[Authorize(Roles = AppRoles.Admin)]
public sealed class AdminMoneyRequestsController(IMoneyRequestService moneyRequestService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AdminMoneyRequestResponse>> Get([FromQuery] AdminMoneyRequestSearchObject search,
        CancellationToken cancellationToken) =>
        moneyRequestService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<AdminMoneyRequestResponse> GetById(int id, CancellationToken cancellationToken) =>
        moneyRequestService.GetByIdAsync(id, cancellationToken);
}
