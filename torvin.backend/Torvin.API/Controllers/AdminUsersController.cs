using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Korisnici (prijava §4.1, master-details): lista s pretragom i statusom, detalj, blokiranje uz razlog i aktivacija.
// Obje akcije vraćaju osvježen detalj
[ApiController]
[Route("admin/users")]
[Authorize(Roles = AppRoles.Administrators)]
public sealed class AdminUsersController(IUserService userService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<UserResponse>> Get([FromQuery] UserSearchObject search, CancellationToken cancellationToken) =>
        userService.GetAllAsync(search, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<UserDetailResponse> GetById(int id, CancellationToken cancellationToken) =>
        userService.GetByIdAsync(id, cancellationToken);

    [HttpGet("{id:int}/photo")]
    public async Task<IActionResult> GetPhoto(int id, CancellationToken cancellationToken)
    {
        var photo = await userService.GetPhotoAsync(id, cancellationToken);
        return File(photo.Data, photo.ContentType);
    }

    [HttpPost("{id:int}/block")]
    public Task<UserDetailResponse> Block(int id, UserBlockRequest request, CancellationToken cancellationToken) =>
        userService.BlockAsync(id, request, cancellationToken);

    [HttpPost("{id:int}/activate")]
    public Task<UserDetailResponse> Activate(int id, CancellationToken cancellationToken) =>
        userService.ActivateAsync(id, cancellationToken);
}
