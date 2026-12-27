using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface INotificationService
{
    Task<PagedResult<NotificationResponse>> GetMineAsync(NotificationSearchObject search,
        CancellationToken cancellationToken = default);

    Task<UnreadCountResponse> GetUnreadCountAsync(CancellationToken cancellationToken = default);

    Task<NotificationResponse> MarkReadAsync(int id, CancellationToken cancellationToken = default);

    Task<int> MarkAllReadAsync(CancellationToken cancellationToken = default);
}

// Čitanje notifikacija prijavljenog korisnika. Piše ih samo Worker (NotificationWriter), a ovdje se mijenja jedino
// da li je pročitana. To nije promjena novca ni statusa procesa, pa nema audit zapisa
public sealed class NotificationService(TorvinDbContext context, ICurrentUserService currentUser) : INotificationService
{
    public const string NotFound = "Notifikacija nije pronađena.";

    public Task<PagedResult<NotificationResponse>> GetMineAsync(NotificationSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Mine(currentUser.UserId);
        if (search.UnreadOnly == true)
        {
            query = query.Where(n => !n.IsRead);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(n => n.Title.Contains(fts) || n.Message.Contains(fts));
        }

        return query
            .OrderByDescending(n => n.CreatedAt)
            .ThenByDescending(n => n.Id)
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);
    }

    // Klijent ovo zove pollingom, pa je to jedan COUNT po indeksu (UserId, IsRead)
    public async Task<UnreadCountResponse> GetUnreadCountAsync(CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var count = await context.Notifications.CountAsync(n => n.UserId == userId && !n.IsRead, cancellationToken);
        return new UnreadCountResponse(count);
    }

    // Već pročitana ostaje kakva jeste, da ReadAt ostane vrijeme prvog čitanja
    public async Task<NotificationResponse> MarkReadAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Tuđa notifikacija daje isti odgovor kao nepostojeća, da se ne otkrije da postoji
        var current = await Mine(userId).Where(n => n.Id == id).Select(ToResponse).FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
        if (current.IsRead)
        {
            return current;
        }

        // Uslov "nije pročitana" je u samom UPDATE-u, pa od dva istovremena prva čitanja upiše samo jedno i drugo ne
        // prepiše ReadAt. ModifiedAt se postavlja ovdje iz istog razloga kao u MarkAllReadAsync
        var now = DateTime.UtcNow;
        await context.Notifications
            .Where(n => n.Id == id && n.UserId == userId && !n.IsRead)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(n => n.IsRead, true)
                .SetProperty(n => n.ReadAt, now)
                .SetProperty(n => n.ModifiedAt, now), cancellationToken);

        return await Mine(userId).Where(n => n.Id == id).Select(ToResponse).FirstAsync(cancellationToken);
    }

    // Jedan UPDATE nad bazom umjesto učitavanja svih nepročitanih. ExecuteUpdate ne ide kroz SaveChanges, pa
    // AuditFieldsInterceptor ne postavi ModifiedAt i postavlja se ovdje. Vraća broj označenih
    public Task<int> MarkAllReadAsync(CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var now = DateTime.UtcNow;
        return context.Notifications
            .Where(n => n.UserId == userId && !n.IsRead)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(n => n.IsRead, true)
                .SetProperty(n => n.ReadAt, now)
                .SetProperty(n => n.ModifiedAt, now), cancellationToken);
    }

    private IQueryable<Notification> Mine(int userId) =>
        context.Notifications.AsNoTracking().Where(n => n.UserId == userId);

    private static readonly Expression<Func<Notification, NotificationResponse>> ToResponse = n =>
        new NotificationResponse(n.Id, n.Type, n.Title, n.Message, n.IsRead, n.ReadAt, n.RelatedEntityId, n.CreatedAt);
}
