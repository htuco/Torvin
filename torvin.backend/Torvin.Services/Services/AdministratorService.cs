using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface IAdministratorService
{
    Task<PagedResult<AdministratorResponse>> GetAllAsync(AdministratorSearchObject search,
        CancellationToken cancellationToken = default);

    Task<AdministratorPasswordResponse> CreateAsync(AdministratorInsertRequest request,
        CancellationToken cancellationToken = default);

    Task<AdministratorPasswordResponse> ResetPasswordAsync(int id, CancellationToken cancellationToken = default);

    Task<AdministratorResponse> DeactivateAsync(int id, UserBlockRequest request,
        CancellationToken cancellationToken = default);

    Task<AdministratorResponse> ActivateAsync(int id, CancellationToken cancellationToken = default);
}

// Administratore dodaje samo administrator sistema, bez registracije. Lozinku pravi server i vraća je jednom, u odgovoru:
// u bazi je hash, a u email, log i audit ne ide. Na listi je i administrator sistema, ali se ovdje ne mijenja
public sealed class AdministratorService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IActiveUserCheck activeUsers,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<AdministratorService> logger) : IAdministratorService
{
    public const string NotFound = "Administrator nije pronađen.";
    public const string SystemAdminIsProtected = "Račun administratora sistema se ne mijenja ovdje.";
    public const string AlreadyInactive = "Administrator je već deaktiviran. Osvježite podatke.";
    public const string AlreadyActive = "Administrator je već aktivan. Osvježite podatke.";

    public Task<PagedResult<AdministratorResponse>> GetAllAsync(AdministratorSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Administrators();
        if (search.IsActive is not null)
        {
            query = query.Where(u => u.IsActive == search.IsActive);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(u => (u.FirstName + " " + u.LastName).Contains(fts) || u.Username.Contains(fts)
                || u.Email.Contains(fts));
        }

        return query
            .OrderByDescending(u => u.CreatedAt)
            .ThenByDescending(u => u.Id)
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<AdministratorPasswordResponse> CreateAsync(AdministratorInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        // Prijava traži malim slovima, kao i kod registracije
        var username = request.Username.Trim().ToLowerInvariant();
        var email = request.Email.Trim().ToLowerInvariant();
        await context.EnsureUsernameAndEmailFreeAsync(username, email, cancellationToken);

        var password = PasswordGenerator.New();
        var administrator = new User
        {
            FirstName = request.FirstName.Trim(),
            LastName = request.LastName.Trim(),
            Username = username,
            Email = email,
            Role = await context.Roles.SingleAsync(r => r.Name == AppRoles.Admin, cancellationToken),
            // Bez registracije nema ni koda: email je unio administrator sistema
            EmailConfirmed = true,
            MustChangePassword = true,
        };

        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            context.Users.Add(administrator);
            context.UserPasswords.Add(new UserPassword { User = administrator, PasswordHash = PasswordHasher.Hash(password) });
            try
            {
                await context.SaveChangesAsync(cancellationToken);
            }
            catch (DbUpdateException)
            {
                // Isto ime ili email je u međuvremenu zauzeo drugi zahtjev, pa je pao unique indeks
                await transaction.RollbackAsync(cancellationToken);
                context.ChangeTracker.Clear();
                await context.EnsureUsernameAndEmailFreeAsync(username, email, cancellationToken);
                throw;
            }

            // Zapis pokazuje na ID, koji postoji tek poslije snimanja
            audit.Add(AuditActions.AdministratorCreated, nameof(User), administrator.Id, currentUser.UserId, null,
                new { administrator.Username, administrator.Email, Role = AppRoles.Admin }, null);
            await context.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        await PublishEmailAsync(administrator.Id,
            AccountEmails.AdministratorCreated(administrator.FirstName, email, username), cancellationToken);
        logger.LogInformation("Administrator {UserId} je dodan, dodao administrator sistema {ActorId}.",
            administrator.Id, currentUser.UserId);
        return new AdministratorPasswordResponse(await GetAsync(administrator.Id, cancellationToken), password);
    }

    public async Task<AdministratorPasswordResponse> ResetPasswordAsync(int id, CancellationToken cancellationToken = default)
    {
        var administrator = await LoadForChangeAsync(id, cancellationToken);
        var password = PasswordGenerator.New();
        var hash = PasswordHasher.Hash(password);

        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            // Nova verzija odmah gasi sve ranije tokene. Zaključavanje se skida, jer je stara lozinka ionako mrtva
            var now = DateTime.UtcNow;
            await context.Users.Where(u => u.Id == id).ExecuteUpdateAsync(s => s
                .SetProperty(u => u.MustChangePassword, true)
                .SetProperty(u => u.TokenVersion, u => u.TokenVersion + 1)
                .SetProperty(u => u.FailedLoginCount, 0)
                .SetProperty(u => u.LockoutEndAt, (DateTime?)null)
                .SetProperty(u => u.ModifiedAt, now), cancellationToken);
            context.UserPasswords.Add(new UserPassword { UserId = id, PasswordHash = hash });
            audit.Add(AuditActions.AdministratorPasswordReset, nameof(User), id, currentUser.UserId, null, null,
                "Postavljena je nova privremena lozinka.");
            await context.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        activeUsers.Forget(id);
        await PublishEmailAsync(id, AccountEmails.AdministratorPasswordReset(administrator.FirstName, administrator.Email),
            cancellationToken);
        logger.LogInformation("Administrator {UserId} je dobio novu privremenu lozinku, postavio {ActorId}.", id,
            currentUser.UserId);
        return new AdministratorPasswordResponse(await GetAsync(id, cancellationToken), password);
    }

    public async Task<AdministratorResponse> DeactivateAsync(int id, UserBlockRequest request,
        CancellationToken cancellationToken = default)
    {
        // Dužina se provjerava i poslije Trim, da razmaci ne prođu kao razlog u audit tragu i emailu
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length < UserBlockRequest.ReasonMinLength)
        {
            throw ValidationException.ForField("reason", UserBlockRequest.ReasonLengthMessage);
        }

        var administrator = await LoadForChangeAsync(id, cancellationToken);
        await SetActiveAsync(id, false, reason, cancellationToken);
        await PublishEmailAsync(id,
            AccountEmails.AdministratorDeactivated(administrator.FirstName, administrator.Email, reason), cancellationToken);
        return await GetAsync(id, cancellationToken);
    }

    public async Task<AdministratorResponse> ActivateAsync(int id, CancellationToken cancellationToken = default)
    {
        var administrator = await LoadForChangeAsync(id, cancellationToken);
        await SetActiveAsync(id, true, null, cancellationToken);
        await PublishEmailAsync(id, AccountEmails.AdministratorActivated(administrator.FirstName, administrator.Email),
            cancellationToken);
        return await GetAsync(id, cancellationToken);
    }

    // Uslovni upis: od dva istovremena zahtjeva prolazi samo jedan, pa nema ni dva zapisa ni dva emaila
    private async Task SetActiveAsync(int id, bool isActive, string? reason, CancellationToken cancellationToken)
    {
        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            var now = DateTime.UtcNow;
            var updated = await context.Users.Where(u => u.Id == id && u.IsActive == !isActive)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(u => u.IsActive, isActive)
                    .SetProperty(u => u.ModifiedAt, now), cancellationToken);
            if (updated == 0)
            {
                throw new BusinessException(isActive ? AlreadyActive : AlreadyInactive);
            }

            audit.Add(isActive ? AuditActions.UserActivated : AuditActions.UserDeactivated, nameof(User), id,
                currentUser.UserId, new { IsActive = !isActive }, new { IsActive = isActive }, reason);
            await context.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        activeUsers.Forget(id);
        logger.LogInformation("Administrator {UserId}: aktivan = {IsActive}, promijenio {ActorId}.", id, isActive,
            currentUser.UserId);
    }

    private IQueryable<User> Administrators() =>
        context.Users.AsNoTracking().Where(u => u.Role.Name == AppRoles.Admin || u.Role.Name == AppRoles.SystemAdmin);

    private Task<AdministratorResponse> GetAsync(int id, CancellationToken cancellationToken) =>
        Administrators().Where(u => u.Id == id).Select(ToResponse).SingleAsync(cancellationToken);

    private async Task<AdministratorResponse> LoadForChangeAsync(int id, CancellationToken cancellationToken)
    {
        var administrator = await Administrators().Where(u => u.Id == id).Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
        return administrator.IsSystemAdmin ? throw new BusinessException(SystemAdminIsProtected) : administrator;
    }

    // Promjena je već snimljena, pa greška reda ne smije javiti da nije uspjela. Ostaje u logu
    private async Task PublishEmailAsync(int userId, EmailRequested message, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.Email, message, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Email o računu administratora {UserId} nije objavljen na red.", userId);
        }
    }

    private static readonly Expression<Func<User, AdministratorResponse>> ToResponse = u => new AdministratorResponse(
        u.Id, u.FirstName, u.LastName, u.PhotoKey, u.Username, u.Email, u.IsActive, u.Role.Name == AppRoles.SystemAdmin,
        u.MustChangePassword, u.CreatedAt, u.LastLoginAt);
}
