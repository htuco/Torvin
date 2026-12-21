using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Torvin.Services.Database;

namespace Torvin.Services.Security;

public interface IActiveUserCheck
{
    Task<bool> IsActiveAsync(int userId, CancellationToken cancellationToken = default);

    void Forget(int userId);
}

// Token blokiranog korisnika je i dalje potpisan i važi do isteka, pa se uz svaki zahtjev provjerava da li je račun
// aktivan. Odgovor se drži u kešu minut, a blokiranje i aktivacija ga brišu, pa sljedeći zahtjev čita bazu.
// Keš je u procesu API-ja, a API ima jednu instancu
public sealed class ActiveUserCheck(TorvinDbContext context, IMemoryCache cache) : IActiveUserCheck
{
    private static readonly TimeSpan CacheDuration = TimeSpan.FromMinutes(1);

    public async Task<bool> IsActiveAsync(int userId, CancellationToken cancellationToken = default)
    {
        if (cache.TryGetValue(Key(userId), out bool isActive))
        {
            return isActive;
        }

        // Nepostojeći korisnik nema pristup, isto kao blokiran
        isActive = await context.Users.AsNoTracking()
            .AnyAsync(u => u.Id == userId && u.IsActive, cancellationToken);
        cache.Set(Key(userId), isActive, CacheDuration);
        return isActive;
    }

    public void Forget(int userId) => cache.Remove(Key(userId));

    private static string Key(int userId) => $"user-active:{userId}";
}
