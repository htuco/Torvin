using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;
using Torvin.Services.StateMachines;

namespace Torvin.Services.Services;

public interface IUserService
{
    Task<PagedResult<UserResponse>> GetAllAsync(UserSearchObject search, CancellationToken cancellationToken = default);

    Task<UserDetailResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<UserDetailResponse> BlockAsync(int id, UserBlockRequest request, CancellationToken cancellationToken = default);

    Task<UserDetailResponse> ActivateAsync(int id, CancellationToken cancellationToken = default);

    Task<ProfilePhoto> GetPhotoAsync(int id, CancellationToken cancellationToken = default);
}

// Korisnici iz pogleda admina (prijava §4.1): lista, detalj, blokiranje i aktivacija. Admin računi nisu na listi i ne
// blokiraju se. Blokiranje u istom snimanju blokira aktivne kartice korisnika i preuzima one koje je sam blokirao (nalozi
// s njih se pauziraju) i ostavlja audit, a postojeći token korisnika odbija se na sljedećem zahtjevu (IActiveUserCheck)
public sealed class UserService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    ICardService cardService,
    ITransactionService transactionService,
    IActiveUserCheck activeUserCheck,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<UserService> logger) : IUserService
{
    public const int RecentTransactionCount = 5;

    public const string NotFound = "Korisnik nije pronađen.";
    public const string PhotoNotFound = "Korisnik nema sliku.";
    public const string AdminCannotBeBlocked = "Administratorski račun se ne može blokirati.";
    public const string BlockedBySystemAdmin = "Korisnika je blokirao administrator sistema, pa ga aktivira samo on.";
    public const string Conflict = "Stanje korisnika se upravo promijenilo. Osvježite podatke i pokušajte ponovo.";

    public Task<PagedResult<UserResponse>> GetAllAsync(UserSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var rows = Rows(Users());
        if (search.Status is not null)
        {
            rows = rows.Where(r => r.Status == search.Status);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            rows = rows.Where(r => r.User.FirstName.Contains(fts) || r.User.LastName.Contains(fts)
                || r.User.Username.Contains(fts) || r.User.Email.Contains(fts));
        }

        return rows
            .OrderByDescending(r => r.User.CreatedAt)
            .ThenByDescending(r => r.User.Id)
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);
    }

    // Upiti idu jedan za drugim, jer jedan DbContext ne radi paralelno. Kartice i transakcije daju njihovi servisi,
    // da oznaka admin blokade i pogled na obje strane transakcije ostanu na jednom mjestu
    public async Task<UserDetailResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var user = await Rows(Users().Where(u => u.Id == id))
            .Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);

        // Kursa nema, pa svaka valuta ima svoj zbir
        var balances = await context.Cards.AsNoTracking()
            .Where(c => c.UserId == id)
            .GroupBy(c => c.Currency.Code)
            .OrderBy(g => g.Key)
            .Select(g => new CurrencyBalanceResponse(g.Key, g.Sum(c => c.Balance)))
            .ToListAsync(cancellationToken);
        var cards = await cardService.GetAllAsync(
            new AdminCardSearchObject { UserId = id, PageSize = BaseSearchObject.MaxPageSize }, cancellationToken);
        var transactions = await transactionService.GetAllAsync(
            new AdminTransactionSearchObject { UserId = id, PageSize = RecentTransactionCount }, cancellationToken);
        var blockedBySystemAdmin = user.Status == UserStatus.Blocked && await BlockedBySystemAdminAsync(id, cancellationToken);
        return new UserDetailResponse(user, balances, cards.Items, transactions.Items, blockedBySystemAdmin);
    }

    public async Task<UserDetailResponse> BlockAsync(int id, UserBlockRequest request,
        CancellationToken cancellationToken = default)
    {
        var user = await LoadForChangeAsync(id, cancellationToken);
        UserStateMachine.EnsureCanBlock(user.Status);

        // Dužina se provjerava i poslije Trim, da razmaci ne prođu kao razlog u audit tragu i emailu
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length < UserBlockRequest.ReasonMinLength)
        {
            throw ValidationException.ForField("reason", UserBlockRequest.ReasonLengthMessage);
        }

        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            // Uslovni upis: od dva istovremena blokiranja prolazi samo jedno, pa nema dvostruke blokade ni dva emaila
            await SetActiveAsync(id, false, UserStateMachine.AlreadyBlocked, cancellationToken);
            audit.Add(AuditActions.UserDeactivated, nameof(User), id, currentUser.UserId,
                new { IsActive = true }, new { IsActive = false }, reason);
            await cardService.BlockCardsAsync(id, reason, cancellationToken);
            await SaveAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        activeUserCheck.Forget(id);
        await PublishEmailAsync(id, AccountEmails.Blocked(user.FirstName, user.Email, reason), cancellationToken);
        logger.LogInformation("Korisnik {UserId} je blokiran, blokirao admin {AdminId}.", id, currentUser.UserId);
        return await GetByIdAsync(id, cancellationToken);
    }

    // Kartice blokirane uz račun ostaju blokirane: ne zna se koje je admin blokirao ranije, pa ih vraća ručno
    public async Task<UserDetailResponse> ActivateAsync(int id, CancellationToken cancellationToken = default)
    {
        var user = await LoadForChangeAsync(id, cancellationToken);
        UserStateMachine.EnsureCanActivate(user.Status);

        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            await SetActiveAsync(id, true, UserStateMachine.NotBlocked, cancellationToken);
            // Poslije upisa, koji drži red korisnika, pa se nova blokada ne može provući između provjere i aktivacije
            if (currentUser.Role != AppRoles.SystemAdmin && await BlockedBySystemAdminAsync(id, cancellationToken))
            {
                throw new ForbiddenException(BlockedBySystemAdmin);
            }

            audit.Add(AuditActions.UserActivated, nameof(User), id, currentUser.UserId,
                new { IsActive = false }, new { IsActive = true }, null);
            await SaveAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        activeUserCheck.Forget(id);
        await PublishEmailAsync(id, AccountEmails.Activated(user.FirstName, user.Email), cancellationToken);
        logger.LogInformation("Korisnik {UserId} je aktiviran, aktivirao admin {AdminId}.", id, currentUser.UserId);
        return await GetByIdAsync(id, cancellationToken);
    }

    public async Task<ProfilePhoto> GetPhotoAsync(int id, CancellationToken cancellationToken = default) =>
        await Users().Where(u => u.Id == id && u.ProfileImage != null)
            .Select(u => new ProfilePhoto(u.ProfileImage!, u.ProfileImageContentType!))
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException(PhotoNotFound);

    // Lista ne čita bajtove slike, samo da li postoji
    private static string? PhotoUrl(int id, bool hasPhoto, DateTime modifiedAt) =>
        hasPhoto ? $"/admin/users/{id}/photo?v={modifiedAt.Ticks}" : null;

    private sealed record UserForChange(string FirstName, string Email, UserStatus Status);

    // Admin račun (i vlastiti) se ne mijenja, jer admin nema kartice ni naloge, a bez admina nema ko da ga vrati.
    // Zato se ovdje čitaju svi računi, a ne samo korisnici: admin dobija jasnu poruku umjesto "nije pronađen"
    private async Task<UserForChange> LoadForChangeAsync(int id, CancellationToken cancellationToken)
    {
        var user = await Rows(context.Users.AsNoTracking().Where(u => u.Id == id))
            .Select(r => new { r.User.FirstName, r.User.Email, Role = r.User.Role.Name, r.Status })
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);

        if (user.Role != AppRoles.User)
        {
            throw new BusinessException(AdminCannotBeBlocked);
        }

        return new UserForChange(user.FirstName, user.Email, user.Status);
    }

    // Ko je blokirao račun zna samo audit trag, a odlučuje posljednja blokada
    private async Task<bool> BlockedBySystemAdminAsync(int id, CancellationToken cancellationToken) =>
        await context.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == nameof(User) && a.EntityId == id && a.Action == AuditActions.UserDeactivated)
            .OrderByDescending(a => a.CreatedAt)
            .ThenByDescending(a => a.Id)
            .Select(a => a.ActorUser!.Role.Name)
            .FirstOrDefaultAsync(cancellationToken) == AppRoles.SystemAdmin;

    // Upis ide samo ako je račun još u očekivanom stanju. Interceptor ne vidi ExecuteUpdate, pa se ModifiedAt postavlja ovdje
    private async Task SetActiveAsync(int id, bool isActive, string conflictMessage, CancellationToken cancellationToken)
    {
        var now = DateTime.UtcNow;
        var updated = await context.Users
            .Where(u => u.Id == id && u.IsActive == !isActive)
            .ExecuteUpdateAsync(s => s
                .SetProperty(u => u.IsActive, isActive)
                .SetProperty(u => u.ModifiedAt, now), cancellationToken);
        if (updated == 0)
        {
            throw new BusinessException(conflictMessage);
        }
    }

    // Kartica promijenjena u isto vrijeme (RowVersion) vraća cijelu promjenu, jer Commit nije pozvan
    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(Conflict);
        }
    }

    // Promjena je već snimljena, pa greška reda ne smije adminu javiti da promjena nije uspjela. Ostaje u logu
    private async Task PublishEmailAsync(int userId, EmailRequested message, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.Email, message, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Email o promjeni računa korisnika {UserId} nije objavljen na red.", userId);
        }
    }

    // Korisnik i njegov status. Ovo je jedino mjesto koje izvodi status (lista, filter, detalj i provjera prije
    // blokiranja ga čitaju odavde), i to u SQL-u: blokada ima prednost, pa potvrda emaila
    private sealed class UserRow
    {
        public User User { get; init; } = null!;
        public UserStatus Status { get; init; }
    }

    private IQueryable<User> Users() =>
        context.Users.AsNoTracking().Where(u => u.Role.Name == AppRoles.User);

    private static IQueryable<UserRow> Rows(IQueryable<User> query) =>
        query.Select(u => new UserRow
        {
            User = u,
            Status = !u.IsActive ? UserStatus.Blocked : !u.EmailConfirmed ? UserStatus.Unverified : UserStatus.Active,
        });

    private static readonly Expression<Func<UserRow, UserResponse>> ToResponse = r => new UserResponse(
        r.User.Id,
        r.User.FirstName,
        r.User.LastName,
        r.User.Username,
        r.User.Email,
        r.User.PhoneNumber,
        r.Status,
        r.User.Cards.Count,
        r.User.CreatedAt,
        r.User.LastLoginAt,
        PhotoUrl(r.User.Id, r.User.ProfileImage != null, r.User.ModifiedAt));
}
