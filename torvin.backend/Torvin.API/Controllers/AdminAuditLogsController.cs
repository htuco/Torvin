using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Audit trag ključnih akcija samo za čitanje: ko je šta uradio, kad i s kojim opisom (upute §7.2)
[ApiController]
[Route("admin/audit-logs")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminAuditLogsController(IAuditService auditService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AuditLogResponse>> Get([FromQuery] AuditLogSearchObject search,
        CancellationToken cancellationToken) =>
        auditService.GetAllAsync(search, cancellationToken);
}
