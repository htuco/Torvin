using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Pregled anomalija za admina: transakcije sa skorom i doprinosom svakog signala, i ishod pregleda. Skor računa Worker
[ApiController]
[Route("admin/anomalies")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminAnomaliesController(IAnomalyService anomalyService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AnomalyResponse>> Get([FromQuery] AnomalySearchObject search, CancellationToken cancellationToken) =>
        anomalyService.GetAllAsync(search, cancellationToken);

    [HttpPost("{id:int}/review")]
    public Task<AnomalyResponse> Review(int id, AnomalyReviewRequest request, CancellationToken cancellationToken) =>
        anomalyService.ReviewAsync(id, request, cancellationToken);
}
