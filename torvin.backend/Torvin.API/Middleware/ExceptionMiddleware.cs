using System.Security.Claims;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Services.Security;

namespace Torvin.API.Middleware;

public sealed class ExceptionMiddleware(RequestDelegate next, ILogger<ExceptionMiddleware> logger)
{
    private const string GenericMessage = "Došlo je do greške. Pokušajte ponovo.";

    public async Task InvokeAsync(HttpContext context)
    {
        try
        {
            await next(context);
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
            // Klijent je prekinuo zahtjev, nema greške za prijavu
        }
        catch (Exception exception) when (!context.Response.HasStarted)
        {
            var (statusCode, body) = Map(exception);

            if (statusCode == StatusCodes.Status500InternalServerError)
            {
                logger.LogError(exception, "Neobrađena greška: {Method} {Path}, korisnik {UserId}",
                    context.Request.Method, context.Request.Path, UserId(context));
            }
            else
            {
                logger.LogWarning("Zahtjev odbijen ({StatusCode}): {Method} {Path}, korisnik {UserId}: {Message}", statusCode,
                    context.Request.Method, context.Request.Path, UserId(context), exception.Message);
            }

            context.Response.StatusCode = statusCode;
            await context.Response.WriteAsJsonAsync(body);
        }
    }

    private static string UserId(HttpContext context) =>
        context.User.FindFirstValue(TorvinClaims.UserId) ?? "bez prijave";

    private static (int StatusCode, ErrorResponse Body) Map(Exception exception) => exception switch
    {
        ValidationException validation => (StatusCodes.Status400BadRequest,
            new ErrorResponse(validation.Message, validation.Errors)),
        BusinessException business => (StatusCodes.Status400BadRequest, new ErrorResponse(business.Message)),
        UnauthorizedException unauthorized => (StatusCodes.Status401Unauthorized, new ErrorResponse(unauthorized.Message)),
        ForbiddenException forbidden => (StatusCodes.Status403Forbidden, new ErrorResponse(forbidden.Message)),
        NotFoundException notFound => (StatusCodes.Status404NotFound, new ErrorResponse(notFound.Message)),
        _ => (StatusCodes.Status500InternalServerError, new ErrorResponse(GenericMessage)),
    };
}
