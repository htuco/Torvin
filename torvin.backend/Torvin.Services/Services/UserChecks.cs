using Microsoft.EntityFrameworkCore;
using Torvin.Model.Exceptions;
using Torvin.Services.Database;

namespace Torvin.Services.Services;

public static class UserChecks
{
    public static async Task EnsureUserActiveAsync(this TorvinDbContext context, int userId,
        CancellationToken cancellationToken)
    {
        if (!await context.Users.AnyAsync(u => u.Id == userId && u.IsActive, cancellationToken))
        {
            throw new ForbiddenException(AuthService.AccountBlocked);
        }
    }
}
