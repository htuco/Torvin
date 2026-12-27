using Microsoft.AspNetCore.Authorization;
using Torvin.Model.Exceptions;
using Torvin.Services.Security;

namespace Torvin.API.Middleware;

// Akcija dostupna i s tokenom izdatim na privremenu lozinku
[AttributeUsage(AttributeTargets.Method)]
public sealed class AllowTemporaryPasswordAttribute : Attribute;

// Administrator s privremenom lozinkom mora je prvo zamijeniti. Provjera je na serveru, da se ekran ne može zaobići
// direktnim pozivom API-ja
public sealed class PasswordChangeMiddleware(RequestDelegate next)
{
    public const string PasswordChangeRequired = "Prvo promijenite privremenu lozinku.";

    public Task InvokeAsync(HttpContext context)
    {
        var endpoint = context.GetEndpoint();
        if (endpoint is not null
            && context.User.HasClaim(claim => claim.Type == TorvinClaims.PasswordChangeRequired)
            && endpoint.Metadata.GetMetadata<IAllowAnonymous>() is null
            && endpoint.Metadata.GetMetadata<AllowTemporaryPasswordAttribute>() is null)
        {
            throw new ForbiddenException(PasswordChangeRequired);
        }

        return next(context);
    }
}
