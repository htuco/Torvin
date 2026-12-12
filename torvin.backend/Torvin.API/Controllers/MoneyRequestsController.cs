using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Zahtjevi za novac prijavljenog korisnika, poslani i primljeni. Učesnik se uzima iz tokena, a tuđi zahtjev daje 404
[ApiController]
[Route("money-requests")]
[Authorize(Roles = AppRoles.User)]
public sealed class MoneyRequestsController(IMoneyRequestService moneyRequestService,
    ITransactionService transactionService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<MoneyRequestResponse>> Get([FromQuery] MoneyRequestSearchObject search,
        CancellationToken cancellationToken) =>
        moneyRequestService.GetMineAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<MoneyRequestResponse> GetById(int id, CancellationToken cancellationToken) =>
        moneyRequestService.GetMineByIdAsync(id, cancellationToken);

    [HttpPost]
    public async Task<IActionResult> Create(MoneyRequestInsertRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await moneyRequestService.CreateAsync(request, cancellationToken));

    [HttpPost("{id:int}/accept")]
    public Task<MoneyRequestResponse> Accept(int id, CancellationToken cancellationToken) =>
        moneyRequestService.AcceptAsync(id, cancellationToken);

    [HttpPost("{id:int}/reject")]
    public Task<MoneyRequestResponse> Reject(int id, MoneyRequestRejectRequest request, CancellationToken cancellationToken) =>
        moneyRequestService.RejectAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/cancel")]
    public Task<MoneyRequestResponse> Cancel(int id, CancellationToken cancellationToken) =>
        moneyRequestService.CancelAsync(id, cancellationToken);

    // Plaćanje prihvaćenog zahtjeva pravi transakciju, pa je 201 s transakcijom, kao prebacivanje balansa
    [HttpPost("{id:int}/pay")]
    public async Task<IActionResult> Pay(int id, MoneyRequestPayRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await transactionService.PayMoneyRequestAsync(id, request, cancellationToken));
}
