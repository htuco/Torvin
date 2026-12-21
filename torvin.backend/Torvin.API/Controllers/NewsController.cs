using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Objavljene obavijesti za mobilnu. Bez uloge na klasi, jer i desktop admin učitava sliku preko istog imageUrl-a:
// servis adminu daje i sliku zakazane objave, a ostalima samo objavljene
[ApiController]
[Route("news")]
[Authorize]
public sealed class NewsController(INewsService newsService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<NewsResponse>> Get([FromQuery] NewsSearchObject search, CancellationToken cancellationToken) =>
        newsService.GetPublishedAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<NewsResponse> GetById(int id, CancellationToken cancellationToken) =>
        newsService.GetPublishedByIdAsync(id, cancellationToken);

    [HttpGet("{id:int}/image")]
    public async Task<IActionResult> GetImage(int id, CancellationToken cancellationToken)
    {
        var image = await newsService.GetImageAsync(id, cancellationToken);
        return File(image.Data, image.ContentType);
    }
}
