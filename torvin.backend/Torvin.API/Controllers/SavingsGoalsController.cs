using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Ciljevi štednje prijavljenog korisnika. Vlasnik se uzima iz tokena, a tuđi cilj daje 404
[ApiController]
[Route("savings-goals")]
[Authorize(Roles = AppRoles.User)]
public sealed class SavingsGoalsController(ISavingsGoalService savingsGoalService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<SavingsGoalResponse>> Get([FromQuery] SavingsGoalSearchObject search,
        CancellationToken cancellationToken) =>
        savingsGoalService.GetMineAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<SavingsGoalResponse> GetById(int id, CancellationToken cancellationToken) =>
        savingsGoalService.GetMineByIdAsync(id, cancellationToken);

    [HttpPost]
    public async Task<IActionResult> Create(SavingsGoalInsertRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await savingsGoalService.CreateAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    public Task<SavingsGoalResponse> Update(int id, SavingsGoalUpdateRequest request, CancellationToken cancellationToken) =>
        savingsGoalService.UpdateAsync(id, request, cancellationToken);

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await savingsGoalService.DeleteAsync(id, cancellationToken);
        return NoContent();
    }

    [HttpPost("{id:int}/deposit")]
    public Task<SavingsGoalResponse> Deposit(int id, SavingsMoveRequest request, CancellationToken cancellationToken) =>
        savingsGoalService.DepositAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/withdraw")]
    public Task<SavingsGoalResponse> Withdraw(int id, SavingsMoveRequest request, CancellationToken cancellationToken) =>
        savingsGoalService.WithdrawAsync(id, request, cancellationToken);

    [HttpGet("{id:int}/movements")]
    public Task<PagedResult<SavingsMovementResponse>> GetMovements(int id, [FromQuery] SavingsMovementSearchObject search,
        CancellationToken cancellationToken) =>
        savingsGoalService.GetMovementsAsync(id, search, cancellationToken);
}
