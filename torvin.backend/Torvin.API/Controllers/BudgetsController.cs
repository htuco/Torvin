using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Mjesečni budžeti prijavljenog korisnika s potrošnjom. Vlasnik se uzima iz tokena, a tuđi budžet daje 404
[ApiController]
[Route("budgets")]
[Authorize(Roles = AppRoles.User)]
public sealed class BudgetsController(IBudgetService budgetService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<BudgetResponse>> Get([FromQuery] BudgetSearchObject search, CancellationToken cancellationToken) =>
        budgetService.GetMineAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<BudgetResponse> GetById(int id, CancellationToken cancellationToken) =>
        budgetService.GetMineByIdAsync(id, cancellationToken);

    [HttpPost]
    public async Task<IActionResult> Create(BudgetInsertRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await budgetService.CreateAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    public Task<BudgetResponse> Update(int id, BudgetUpdateRequest request, CancellationToken cancellationToken) =>
        budgetService.UpdateAsync(id, request, cancellationToken);

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await budgetService.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
