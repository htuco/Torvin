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

    // Sve zauzete vrijednosti se vraćaju odjednom, da se forma ne ispravlja dvaput
    public static async Task EnsureUsernameAndEmailFreeAsync(this TorvinDbContext context, string username, string email,
        CancellationToken cancellationToken)
    {
        var errors = new Dictionary<string, string[]>();
        if (await context.Users.AnyAsync(u => u.Username == username, cancellationToken))
        {
            errors["username"] = [AuthService.UsernameTaken];
        }

        if (await context.Users.AnyAsync(u => u.Email == email, cancellationToken))
        {
            errors["email"] = [AuthService.EmailTaken];
        }

        if (errors.Count > 0)
        {
            throw new ValidationException(errors);
        }
    }
}
