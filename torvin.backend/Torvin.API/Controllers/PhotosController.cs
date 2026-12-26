using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Profilna slika bilo koje osobe. Ključ stiže samo uz njeno ime (transakcija, zahtjev, nalog, pretraga...), pa ko osobu ne
// vidi, ne zna ni ključ, a pogrešan daje 404
[ApiController]
[Route("photos")]
[Authorize]
public sealed class PhotosController(IProfileService profileService) : ControllerBase
{
    [HttpGet("{key}")]
    public async Task<IActionResult> Get(string key, CancellationToken cancellationToken)
    {
        var photo = await profileService.GetPhotoAsync(key, cancellationToken);
        return File(photo.Data, photo.ContentType);
    }
}
