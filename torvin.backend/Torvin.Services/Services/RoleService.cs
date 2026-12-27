using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface IRoleService : ICRUDService<RoleResponse, RoleSearchObject, RoleRequest, RoleRequest>;

// Prava su vezana za nazive sistemskih uloga (AppRoles), pa se one ne preimenuju i ne brišu. Nova uloga nema prava dok
// ih kod ne uvede, isto kao novi status
public sealed class RoleService(
    TorvinDbContext context,
    ReferenceDataCache cache,
    ICurrentUserService currentUser,
    IAuditService audit,
    ILogger<RoleService> logger)
    : BaseCRUDService<RoleResponse, RoleSearchObject, Role, RoleRequest, RoleRequest>(
        context, cache, currentUser, audit, logger), IRoleService
{
    protected override string NotFoundMessage => "Uloga nije pronađena.";

    protected override string Title => "Uloga";

    public static string SystemRole(string name) => $"Uloga {name} je sistemska i ne može se mijenjati ni obrisati.";

    protected override IQueryable<Role> AddFilter(IQueryable<Role> query, RoleSearchObject search)
    {
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(role => role.Name.Contains(fts));
        }

        return query;
    }

    protected override async Task BeforeUpdateAsync(int id, RoleRequest request, CancellationToken cancellationToken) =>
        EnsureNotSystem(await Context.Roles.Where(role => role.Id == id).Select(role => role.Name).FirstAsync(cancellationToken));

    protected override async Task BeforeDeleteAsync(Role role, CancellationToken cancellationToken)
    {
        EnsureNotSystem(role.Name);
        ThrowIfInUse($"Uloga {role.Name}",
            ("korisnici", await Context.Users.CountAsync(user => user.RoleId == role.Id, cancellationToken)));
    }

    private static void EnsureNotSystem(string name)
    {
        if (AppRoles.All.Contains(name))
        {
            throw new BusinessException(SystemRole(name));
        }
    }
}
