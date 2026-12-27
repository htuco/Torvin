using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Sve transakcije u sistemu s filterima (prijava §4.1). Samo čitanje: novac pomjeraju korisnici, a admin samo
// odobravanjem poništenja
[ApiController]
[Route("admin/transactions")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminTransactionsController(ITransactionService transactionService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<AdminTransactionResponse>> Get([FromQuery] AdminTransactionSearchObject search,
        CancellationToken cancellationToken) =>
        transactionService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<AdminTransactionResponse> GetById(int id, CancellationToken cancellationToken) =>
        transactionService.GetByIdAsync(id, cancellationToken);
}
