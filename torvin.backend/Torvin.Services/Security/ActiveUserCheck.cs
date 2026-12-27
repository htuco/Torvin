using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Torvin.Services.Database;

namespace Torvin.Services.Security;

public interface IActiveUserCheck
{
    // Račun je aktivan i token je izdan poslije zadnje promjene lozinke
    Task<bool> IsActiveAsync(int userId, int tokenVersion = 0, CancellationToken cancellationToken = default);

    void Forget(int userId);
}

// Token blokiranog korisnika, ili izdan prije promjene lozinke, je i dalje potpisan i važi do isteka, pa se uz svaki
// zahtjev provjerava račun. Odgovor se drži u kešu minut, a blokiranje, aktivacija i nova lozinka ga brišu.
// Keš je u procesu API-ja, a API ima jednu instancu
public sealed class ActiveUserCheck(TorvinDbContext context, IMemoryCache cache) : IActiveUserCheck
{
    private static readonly TimeSpan CacheDuration = TimeSpan.FromMinutes(1);

    private sealed record Account(bool IsActive, int TokenVersion);

    public async Task<bool> IsActiveAsync(int userId, int tokenVersion = 0, CancellationToken cancellationToken = default)
    {
        // Token noviji od keša znači da je keš zastario (upisan baš prije nove lozinke), pa se čita ponovo
        if (!cache.TryGetValue(Key(userId), out Account? account) || tokenVersion > account!.TokenVersion)
        {
            // Nepostojeći korisnik nema pristup, isto kao blokiran
            account = await context.Users.AsNoTracking()
                .Where(u => u.Id == userId)
                .Select(u => new Account(u.IsActive, u.TokenVersion))
                .FirstOrDefaultAsync(cancellationToken) ?? new Account(false, 0);
            cache.Set(Key(userId), account, CacheDuration);
        }

        return account.IsActive && account.TokenVersion == tokenVersion;
    }

    public void Forget(int userId) => cache.Remove(Key(userId));

    private static string Key(int userId) => $"user-active:{userId}";
}
