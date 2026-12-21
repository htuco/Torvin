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
}

// Korisnici iz pogleda admina (prijava §4.1): lista, detalj, blokiranje i aktivacija. Admin računi nisu na listi i ne
// blokiraju se. Blokiranje u istom snimanju blokira aktivne kartice korisnika (nalozi s njih se pauziraju) i ostavlja
// audit, a postojeći token korisnika odbija se na sljedećem zahtjevu (IActiveUserCheck)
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
    public const string AdminCannotBeBlocked = "Administratorski račun se ne može blokirati.";
    public const string Conflict = "Stanje korisnika se upravo promijenilo. Osvježite podatke i pokušajte ponovo.";

    public Task<PagedResult<UserResponse>> GetAllAsync(UserSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Users();
        if (search.Status is not null)
        {
            query = search.Status switch
            {
                UserStatus.Blocked => query.Where(u => !u.IsActive),
                UserStatus.Unverified => query.Where(u => u.IsActive && !u.EmailConfirmed),
                _ => query.Where(u => u.IsActive && u.EmailConfirmed),
            };
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(u => u.FirstName.Contains(fts) || u.LastName.Contains(fts)
                || u.Username.Contains(fts) || u.Email.Contains(fts));
        }

        return ToResponses(query.OrderByDescending(u => u.CreatedAt).ThenByDescending(u => u.Id))
            .ToPagedResultAsync(search, cancellationToken);
    }

    // Upiti idu jedan za drugim, jer jedan DbContext ne radi paralelno. Kartice i transakcije daju njihovi servisi,
    // da oznaka admin blokade i pogled na obje strane transakcije ostanu na jednom mjestu
    public async Task<UserDetailResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var user = await ToResponses(Users().Where(u => u.Id == id)).FirstOrDefaultAsync(cancellationToken)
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
        return new UserDetailResponse(user, balances, cards.Items, transactions.Items);
    }

    public async Task<UserDetailResponse> BlockAsync(int id, UserBlockRequest request,
        CancellationToken cancellationToken = default)
    {
        var user = await LoadForChangeAsync(id, cancellationToken);
        UserStateMachine.EnsureCanBlock(UserStateMachine.StatusOf(user.IsActive, user.EmailConfirmed));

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
            await cardService.BlockActiveCardsAsync(id, reason, cancellationToken);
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
        UserStateMachine.EnsureCanActivate(UserStateMachine.StatusOf(user.IsActive, user.EmailConfirmed));

        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            await SetActiveAsync(id, true, UserStateMachine.NotBlocked, cancellationToken);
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

    private sealed record UserForChange(string FirstName, string Email, bool IsActive, bool EmailConfirmed);

    // Admin račun (i vlastiti) se ne mijenja, jer admin nema kartice ni naloge, a bez admina nema ko da ga vrati
    private async Task<UserForChange> LoadForChangeAsync(int id, CancellationToken cancellationToken)
    {
        var user = await context.Users.AsNoTracking()
            .Where(u => u.Id == id)
            .Select(u => new { u.FirstName, u.Email, u.IsActive, u.EmailConfirmed, Role = u.Role.Name })
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);

        if (user.Role != AppRoles.User)
        {
            throw new BusinessException(AdminCannotBeBlocked);
        }

        return new UserForChange(user.FirstName, user.Email, user.IsActive, user.EmailConfirmed);
    }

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

    private IQueryable<User> Users() =>
        context.Users.AsNoTracking().Where(u => u.Role.Name == AppRoles.User);

    private static IQueryable<UserResponse> ToResponses(IQueryable<User> query) =>
        query.Select(u => new UserResponse(
            u.Id,
            u.FirstName,
            u.LastName,
            u.Username,
            u.Email,
            u.PhoneNumber,
            !u.IsActive ? UserStatus.Blocked : !u.EmailConfirmed ? UserStatus.Unverified : UserStatus.Active,
            u.Cards.Count,
            u.CreatedAt,
            u.LastLoginAt));
}
