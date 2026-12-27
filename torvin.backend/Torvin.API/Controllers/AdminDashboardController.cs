using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Responses;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Admin dashboard jednim pozivom: KPI, promet i grafikon za izabrani period, posljednje transakcije i "Čeka na obradu"
[ApiController]
[Route("admin/dashboard")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminDashboardController(IAdminDashboardService dashboardService) : ControllerBase
{
    [HttpGet]
    public Task<AdminDashboardResponse> Get([FromQuery] AdminDashboardRange range = AdminDashboardRange.Last30Days,
        CancellationToken cancellationToken = default) =>
        dashboardService.GetAsync(range, cancellationToken);
}
