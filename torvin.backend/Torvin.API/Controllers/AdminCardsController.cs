using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Pregled svih kartica, ručna promjena statusa i dodavanje sredstava, oboje uz obavezan razlog (prijava §4.1)
[ApiController]
[Route("admin/cards")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminCardsController(ICardService cardService, ITransactionService transactionService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<CardResponse>> Get([FromQuery] AdminCardSearchObject search, CancellationToken cancellationToken) =>
        cardService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<CardResponse> GetById(int id, CancellationToken cancellationToken) =>
        cardService.GetByIdAsync(id, cancellationToken);

    [HttpPut("{id:int}/status")]
    public Task<CardResponse> ChangeStatus(int id, CardStatusChangeRequest request, CancellationToken cancellationToken) =>
        cardService.ChangeStatusAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/top-up")]
    public async Task<IActionResult> TopUp(int id, CardTopUpRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await transactionService.TopUpAsync(id, request, cancellationToken));
}
