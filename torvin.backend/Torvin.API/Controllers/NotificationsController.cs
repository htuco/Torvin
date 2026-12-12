using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Constants;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

// Notifikacije prijavljenog korisnika. Broj nepročitanih mobilna čita pollingom, a tuđa notifikacija daje 404
[ApiController]
[Route("notifications")]
[Authorize(Roles = AppRoles.User)]
public sealed class NotificationsController(INotificationService notificationService) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<NotificationResponse>> Get([FromQuery] NotificationSearchObject search,
        CancellationToken cancellationToken) =>
        notificationService.GetMineAsync(search, cancellationToken);

    [HttpGet("unread-count")]
    public Task<UnreadCountResponse> GetUnreadCount(CancellationToken cancellationToken) =>
        notificationService.GetUnreadCountAsync(cancellationToken);

    [HttpPost("{id:int}/read")]
    public Task<NotificationResponse> MarkRead(int id, CancellationToken cancellationToken) =>
        notificationService.MarkReadAsync(id, cancellationToken);

    [HttpPost("read-all")]
    public async Task<IActionResult> MarkAllRead(CancellationToken cancellationToken)
    {
        await notificationService.MarkAllReadAsync(cancellationToken);
        return NoContent();
    }
}
