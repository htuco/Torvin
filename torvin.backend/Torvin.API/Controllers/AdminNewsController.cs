using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Obavijesti administracije (prijava §4.1): kreiranje i izmjena idu kao multipart forma sa slikom. Brisanje je mekano
[ApiController]
[Route("admin/news")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminNewsController(INewsService newsService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<NewsResponse>> Get([FromQuery] AdminNewsSearchObject search, CancellationToken cancellationToken) =>
        newsService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<NewsResponse> GetById(int id, CancellationToken cancellationToken) =>
        newsService.GetByIdAsync(id, cancellationToken);

    [HttpPost]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> Create([FromForm] NewsRequest request, IFormFile? image,
        CancellationToken cancellationToken)
    {
        var created = await newsService.CreateAsync(request, image, cancellationToken);
        return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
    }

    [HttpPut("{id:int}")]
    [Consumes("multipart/form-data")]
    public Task<NewsResponse> Update(int id, [FromForm] NewsRequest request, IFormFile? image,
        CancellationToken cancellationToken) =>
        newsService.UpdateAsync(id, request, image, cancellationToken);

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await newsService.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
