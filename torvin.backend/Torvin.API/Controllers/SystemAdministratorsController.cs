using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Upravljanje administratorima, samo za administratora sistema. Privremena lozinka je jedino u odgovoru na dodavanje i na
// novu lozinku, i kasnije se ne može pročitati
[ApiController]
[Route("system/administrators")]
[Authorize(Roles = AppRoles.SystemAdmin)]
public sealed class SystemAdministratorsController(IAdministratorService administratorService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AdministratorResponse>> Get([FromQuery] AdministratorSearchObject search,
        CancellationToken cancellationToken) => administratorService.GetAllAsync(search, cancellationToken);

    [HttpPost]
    public async Task<IActionResult> Create(AdministratorInsertRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await administratorService.CreateAsync(request, cancellationToken));

    [HttpPost("{id:int}/password")]
    public Task<AdministratorPasswordResponse> ResetPassword(int id, CancellationToken cancellationToken) =>
        administratorService.ResetPasswordAsync(id, cancellationToken);

    [HttpPost("{id:int}/deactivate")]
    public Task<AdministratorResponse> Deactivate(int id, UserBlockRequest request, CancellationToken cancellationToken) =>
        administratorService.DeactivateAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/activate")]
    public Task<AdministratorResponse> Activate(int id, CancellationToken cancellationToken) =>
        administratorService.ActivateAsync(id, cancellationToken);
}
