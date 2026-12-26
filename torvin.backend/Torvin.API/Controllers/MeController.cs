using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.API.Middleware;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Profil prijavljenog korisnika. Nijedna ruta ne prima ID: korisnik je uvijek iz tokena
[ApiController]
[Route("me")]
[Authorize]
public sealed class MeController(IProfileService profileService, IAuthService authService) : ControllerBase
{
    [HttpGet]
    public Task<ProfileResponse> Get(CancellationToken cancellationToken) => profileService.GetAsync(cancellationToken);

    [HttpPut]
    public Task<ProfileResponse> Update(ProfileUpdateRequest request, CancellationToken cancellationToken) =>
        profileService.UpdateAsync(request, cancellationToken);

    // Vraća novi token: promjena lozinke poništava sve ranije izdane, i onaj kojim je zahtjev poslan
    [HttpPut("password")]
    [AllowTemporaryPassword]
    public Task<LoginResponse> ChangePassword(PasswordChangeRequest request, CancellationToken cancellationToken) =>
        authService.ChangePasswordAsync(request, cancellationToken);

    [HttpGet("photo")]
    public async Task<IActionResult> GetPhoto(CancellationToken cancellationToken)
    {
        var photo = await profileService.GetPhotoAsync(cancellationToken);
        return File(photo.Data, photo.ContentType);
    }

    [HttpPut("photo")]
    [Consumes("multipart/form-data")]
    public Task<ProfileResponse> SetPhoto(IFormFile? image, CancellationToken cancellationToken) =>
        profileService.SetPhotoAsync(image, cancellationToken);

    [HttpDelete("photo")]
    public Task<ProfileResponse> DeletePhoto(CancellationToken cancellationToken) =>
        profileService.DeletePhotoAsync(cancellationToken);
}
