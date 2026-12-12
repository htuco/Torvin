using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Početna mobilne jednim pozivom: balans po valuti, otvorene kartice i zadnje transakcije prijavljenog korisnika
[ApiController]
[Route("dashboard")]
[Authorize(Roles = AppRoles.User)]
public sealed class DashboardController(IDashboardService dashboardService) : ControllerBase
{
    [HttpGet]
    public Task<DashboardResponse> Get(CancellationToken cancellationToken) =>
        dashboardService.GetMineAsync(cancellationToken);
}
