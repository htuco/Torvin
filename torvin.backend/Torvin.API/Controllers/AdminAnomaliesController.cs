using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Pregled anomalija za admina: transakcije sa skorom i doprinosom svakog signala. Samo čitanje, a skor računa Worker
[ApiController]
[Route("admin/anomalies")]
[Authorize(Roles = AppRoles.Admin)]
public sealed class AdminAnomaliesController(IAnomalyService anomalyService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AnomalyResponse>> Get([FromQuery] AnomalySearchObject search, CancellationToken cancellationToken) =>
        anomalyService.GetAllAsync(search, cancellationToken);
}
