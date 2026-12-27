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
using Torvin.Model.Validation;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;
using Torvin.Services.StateMachines;

namespace Torvin.Services.Services;

public interface IMoneyRequestService
{
    Task<PagedResult<MoneyRequestResponse>> GetMineAsync(MoneyRequestSearchObject search,
        CancellationToken cancellationToken = default);

    Task<MoneyRequestResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<MoneyRequestResponse> CreateAsync(MoneyRequestInsertRequest request, CancellationToken cancellationToken = default);

    Task<MoneyRequestResponse> AcceptAsync(int id, CancellationToken cancellationToken = default);

    Task<MoneyRequestResponse> RejectAsync(int id, ReasonRequest request,
        CancellationToken cancellationToken = default);

    Task<MoneyRequestResponse> CancelAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<AdminMoneyRequestResponse>> GetAllAsync(AdminMoneyRequestSearchObject search,
        CancellationToken cancellationToken = default);

    Task<AdminMoneyRequestResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<AdminMoneyRequestResponse> CancelByAdminAsync(int id, ReasonRequest request,
        CancellationToken cancellationToken = default);
}

// Zahtjevi za novac prijavljenog korisnika: slanje, liste i prelazi koji ne pomjeraju novac. Svaki prelaz ide kroz
// MoneyRequestStateMachine, ostavlja audit zapis u istom snimanju i poslije snimanja šalje MoneyRequestStatusChanged. Plaćanje je knjiženje prenosa, pa je u
// TransactionService.PayMoneyRequestAsync, u istoj DB transakciji s prenosom
public sealed class MoneyRequestService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<MoneyRequestService> logger) : IMoneyRequestService
{
    public const string NotFound = "Zahtjev za novac nije pronađen.";
    public const string CannotRequestFromSelf = "Ne možete tražiti novac od sebe.";
    public const string AlreadyOpen = "Već imate otvoren zahtjev prema ovom korisniku.";
    public const string Conflict = "Zahtjev je u međuvremenu promijenjen. Osvježite podatke i pokušajte ponovo.";

    public static string RequesterHasNoCard(string currencyCode) => $"Nemate aktivnu karticu u valuti {currencyCode}.";

    // Otvoren zahtjev još čeka odgovor ili plaćanje. Prema istoj osobi može biti samo jedan (i filtrirani unique indeks)
    private static readonly MoneyRequestStatus[] OpenStatuses = [MoneyRequestStatus.Pending, MoneyRequestStatus.Accepted];

    public Task<PagedResult<MoneyRequestResponse>> GetMineAsync(MoneyRequestSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        return Filter(Mine(userId), search, userId)
            .OrderByDescending(r => r.CreatedAt)
            .ThenByDescending(r => r.Id)
            .Select(ToResponse(userId))
            .ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<MoneyRequestResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        return await Mine(userId).Where(r => r.Id == id)
            .Select(ToResponse(userId))
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
    }

    // Nadzor svih zahtjeva između korisnika (prijava §4.1). Samo čitanje, jer zahtjevom upravljaju njegovi učesnici
    public Task<PagedResult<AdminMoneyRequestResponse>> GetAllAsync(AdminMoneyRequestSearchObject search,
        CancellationToken cancellationToken = default) =>
        AdminFilter(context.MoneyRequests.AsNoTracking(), search)
            .OrderByDescending(r => r.CreatedAt)
            .ThenByDescending(r => r.Id)
            .Select(ToAdminResponse)
            .ToPagedResultAsync(search, cancellationToken);

    public async Task<AdminMoneyRequestResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default) =>
        await context.MoneyRequests.AsNoTracking().Where(r => r.Id == id)
            .Select(ToAdminResponse)
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException(NotFound);

    public async Task<MoneyRequestResponse> CreateAsync(MoneyRequestInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi bez validacije modela
        if (!Money.IsValidAmount(request.Amount))
        {
            throw ValidationException.ForField("amount", Money.InvalidAmount);
        }

        await context.EnsureUserActiveAsync(userId, cancellationToken);

        if (request.PayerUserId == userId)
        {
            throw ValidationException.ForField("payerUserId", CannotRequestFromSelf);
        }

        // Isto pravilo kao za primaoca prenosa: za nepostojeći, blokiran, admin i nepotvrđen račun poruka je ista
        if (!await context.Users.Where(u => u.Id == request.PayerUserId).AnyAsync(RecipientService.CanReceiveMoney,
                cancellationToken))
        {
            throw ValidationException.ForField("payerUserId", TransactionService.RecipientNotFound);
        }

        var currencyCode = await context.Currencies
            .Where(c => c.Id == request.CurrencyId)
            .Select(c => c.Code)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw ValidationException.ForField("currencyId", CardService.CurrencyMissing);

        // Novac stiže na moju aktivnu karticu u valuti zahtjeva, pa bez nje zahtjev ne bi mogao biti plaćen
        if (!await context.Cards.AnyAsync(c => c.UserId == userId && c.CurrencyId == request.CurrencyId
                && c.CardStatus.Code == CardStatusCodes.Active, cancellationToken))
        {
            throw ValidationException.ForField("currencyId", RequesterHasNoCard(currencyCode));
        }

        if (await context.MoneyRequests.AnyAsync(r => r.RequesterUserId == userId && r.PayerUserId == request.PayerUserId
                && OpenStatuses.Contains(r.Status), cancellationToken))
        {
            throw new BusinessException(AlreadyOpen);
        }

        var moneyRequest = new MoneyRequest
        {
            RequesterUserId = userId,
            PayerUserId = request.PayerUserId,
            Amount = request.Amount,
            CurrencyId = request.CurrencyId,
            Note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim(),
        };
        // Zahtjev i audit s njegovim ID-em su dva snimanja jedne akcije
        await using (var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            context.MoneyRequests.Add(moneyRequest);

            // Dva istovremena slanja prema istoj osobi: drugo odbije filtrirani unique indeks, s istom porukom
            try
            {
                await context.SaveChangesAsync(cancellationToken);
            }
            catch (DbUpdateException)
            {
                throw new BusinessException(AlreadyOpen);
            }

            audit.Add(AuditActions.MoneyRequestCreated, nameof(MoneyRequest), moneyRequest.Id, userId, null,
                new { Status = moneyRequest.Status.ToString(), moneyRequest.Amount }, "Poslan je zahtjev za novac.");
            await context.SaveChangesAsync(cancellationToken);
            await dbTransaction.CommitAsync(cancellationToken);
        }

        logger.LogInformation("Zahtjev za novac {MoneyRequestId}: korisnik {RequesterUserId} traži od korisnika {PayerUserId}.",
            moneyRequest.Id, userId, request.PayerUserId);
        await PublishStatusChangedAsync(moneyRequest, null, cancellationToken);
        return await GetMineByIdAsync(moneyRequest.Id, cancellationToken);
    }

    public Task<MoneyRequestResponse> AcceptAsync(int id, CancellationToken cancellationToken = default) =>
        ChangeAndSaveAsync(id, MoneyRequestStatus.Accepted, null, "Zahtjev za novac prihvaćen.", cancellationToken);

    public Task<MoneyRequestResponse> RejectAsync(int id, ReasonRequest request,
        CancellationToken cancellationToken = default)
    {
        // Dužina se provjerava i poslije Trim, da razmaci ne prođu kao razlog
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length is < ReasonRequest.ReasonMinLength or > ReasonRequest.ReasonMaxLength)
        {
            throw ValidationException.ForField("reason", ReasonRequest.ReasonLengthMessage);
        }

        return ChangeAndSaveAsync(id, MoneyRequestStatus.Rejected, reason, $"Zahtjev za novac odbijen. Razlog: {reason}",
            cancellationToken);
    }

    public Task<MoneyRequestResponse> CancelAsync(int id, CancellationToken cancellationToken = default) =>
        ChangeAndSaveAsync(id, MoneyRequestStatus.Cancelled, null, "Zahtjev za novac otkazan.", cancellationToken);

    // Admin zaustavlja otvoren zahtjev uz razlog koji vide obje strane. Računi strana se ne provjeravaju, jer se otkazuje i
    // zahtjev blokiranog korisnika
    public async Task<AdminMoneyRequestResponse> CancelByAdminAsync(int id, ReasonRequest request,
        CancellationToken cancellationToken = default)
    {
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length is < ReasonRequest.ReasonMinLength or > ReasonRequest.ReasonMaxLength)
        {
            throw ValidationException.ForField("reason", ReasonRequest.ReasonLengthMessage);
        }

        var moneyRequest = await context.MoneyRequests.FirstOrDefaultAsync(r => r.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        await ApplyAsync(moneyRequest, MoneyRequestStatus.Cancelled, MoneyRequestActor.Admin, currentUser.UserId, reason,
            $"Administrator je otkazao zahtjev za novac. Razlog: {reason}", cancellationToken);
        return await GetByIdAsync(id, cancellationToken);
    }

    // Akter je strana na kojoj je prijavljeni korisnik u ovom zahtjevu. Ko smije koji prelaz, odlučuje state machine
    public static MoneyRequestActor ActorOf(MoneyRequest request, int userId) =>
        request.PayerUserId == userId ? MoneyRequestActor.Payer : MoneyRequestActor.Requester;

    private async Task<MoneyRequestResponse> ChangeAndSaveAsync(int id, MoneyRequestStatus toStatus, string? reason,
        string description, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        // Tuđi zahtjev daje isti odgovor kao nepostojeći, da se ne otkrije da postoji
        var moneyRequest = await context.MoneyRequests
            .FirstOrDefaultAsync(r => r.Id == id && (r.RequesterUserId == userId || r.PayerUserId == userId), cancellationToken)
            ?? throw new NotFoundException(NotFound);

        await ApplyAsync(moneyRequest, toStatus, ActorOf(moneyRequest, userId), userId, reason, description, cancellationToken);
        return await GetMineByIdAsync(moneyRequest.Id, cancellationToken);
    }

    // Prelaz zajednički korisniku i adminu: provjera, polja, audit, snimanje, pa poruka Workeru
    private async Task ApplyAsync(MoneyRequest moneyRequest, MoneyRequestStatus toStatus, MoneyRequestActor actor, int userId,
        string? reason, string description, CancellationToken cancellationToken)
    {
        var oldStatus = moneyRequest.Status;
        MoneyRequestStateMachine.EnsureCanChange(oldStatus, toStatus, actor);

        moneyRequest.Status = toStatus;
        if (toStatus is MoneyRequestStatus.Accepted or MoneyRequestStatus.Rejected)
        {
            moneyRequest.RespondedAt = DateTime.UtcNow;
        }

        // U tragu su samo promijenjena polja: razlog kod odbijanja i kad otkaže admin
        object newValues = new { Status = toStatus.ToString() };
        if (toStatus == MoneyRequestStatus.Rejected)
        {
            moneyRequest.RejectionReason = reason;
            newValues = new { Status = toStatus.ToString(), RejectionReason = reason };
        }
        else if (actor == MoneyRequestActor.Admin)
        {
            moneyRequest.CancellationReason = reason;
            newValues = new { Status = toStatus.ToString(), CancellationReason = reason };
        }

        audit.Add(AuditActions.MoneyRequestStatusChanged, nameof(MoneyRequest), moneyRequest.Id, userId,
            new { Status = oldStatus.ToString() }, newValues, description);

        // Dvije istovremene akcije nad istim zahtjevom: Status je concurrency token, pa drugi upis ne uspijeva
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(Conflict);
        }

        logger.LogInformation("Zahtjev za novac {MoneyRequestId}: {OldStatus} → {NewStatus}, promijenio korisnik {UserId}.",
            moneyRequest.Id, oldStatus, toStatus, userId);
        await PublishStatusChangedAsync(moneyRequest, oldStatus, cancellationToken);
    }

    // Prelaz je već snimljen, pa greška reda ne smije korisniku javiti da prelaz nije uspio. Ostaje u logu
    private async Task PublishStatusChangedAsync(MoneyRequest moneyRequest, MoneyRequestStatus? oldStatus,
        CancellationToken cancellationToken)
    {
        var message = new MoneyRequestStatusChanged(Guid.NewGuid(), moneyRequest.Id, oldStatus, moneyRequest.Status);
        try
        {
            await publisher.PublishAsync(QueueNames.MoneyRequestStatus, message, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Promjena zahtjeva za novac {MoneyRequestId} nije objavljena na red.", moneyRequest.Id);
        }
    }

    // Token blokiranog korisnika važi do isteka, pa se račun provjerava prije svake izmjene: blokiran korisnik ne šalje
    // zahtjeve, ne prihvata ih (prihvatanje je obećanje plaćanja), ne odbija ni ne otkazuje
    // Moji zahtjevi: oni koje sam poslao i oni u kojima se novac traži od mene
    private IQueryable<MoneyRequest> Mine(int userId) =>
        context.MoneyRequests.AsNoTracking().Where(r => r.RequesterUserId == userId || r.PayerUserId == userId);

    private static IQueryable<MoneyRequest> Filter(IQueryable<MoneyRequest> query, MoneyRequestSearchObject search, int userId)
    {
        if (search.DateFrom > search.DateTo)
        {
            throw ValidationException.ForField("dateTo", TransactionService.DateRangeInvalid);
        }

        if (search.Direction == TransactionDirection.Sent)
        {
            query = query.Where(r => r.RequesterUserId == userId);
        }
        else if (search.Direction == TransactionDirection.Received)
        {
            query = query.Where(r => r.PayerUserId == userId);
        }

        if (search.Status is not null)
        {
            query = query.Where(r => r.Status == search.Status);
        }

        // CreatedAt je u UTC-u, pa se granice perioda porede kao UTC trenuci. Kraj perioda je isključiv
        if (search.DateFrom is not null)
        {
            var from = search.DateFrom.Value.UtcDateTime;
            query = query.Where(r => r.CreatedAt >= from);
        }

        if (search.DateTo is not null)
        {
            var to = search.DateTo.Value.UtcDateTime;
            query = query.Where(r => r.CreatedAt < to);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(r => (r.Note != null && r.Note.Contains(fts))
                || (r.RequesterUserId == userId
                    ? (r.PayerUser.FirstName + " " + r.PayerUser.LastName).Contains(fts)
                        || r.PayerUser.Username.Contains(fts)
                    : (r.RequesterUser.FirstName + " " + r.RequesterUser.LastName).Contains(fts)
                        || r.RequesterUser.Username.Contains(fts)));
        }

        return query;
    }

    // Korisnik je podnosilac ili platilac, a Fts traži po napomeni i imenu obje strane
    private static IQueryable<MoneyRequest> AdminFilter(IQueryable<MoneyRequest> query, AdminMoneyRequestSearchObject search)
    {
        TransactionService.EnsureValidRanges(search.DateFrom, search.DateTo, null, null);

        if (search.Status is not null)
        {
            query = query.Where(r => r.Status == search.Status);
        }

        if (search.DateFrom is not null)
        {
            var from = search.DateFrom.Value.UtcDateTime;
            query = query.Where(r => r.CreatedAt >= from);
        }

        if (search.DateTo is not null)
        {
            var to = search.DateTo.Value.UtcDateTime;
            query = query.Where(r => r.CreatedAt < to);
        }

        if (search.UserId is not null)
        {
            query = query.Where(r => r.RequesterUserId == search.UserId || r.PayerUserId == search.UserId);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(r => (r.Note != null && r.Note.Contains(fts))
                || (r.RequesterUser.FirstName + " " + r.RequesterUser.LastName).Contains(fts)
                || r.RequesterUser.Username.Contains(fts)
                || (r.PayerUser.FirstName + " " + r.PayerUser.LastName).Contains(fts)
                || r.PayerUser.Username.Contains(fts));
        }

        return query;
    }

    private static readonly Expression<Func<MoneyRequest, AdminMoneyRequestResponse>> ToAdminResponse =
        r => new AdminMoneyRequestResponse(
            r.Id,
            r.RequesterUserId,
            r.RequesterUser.FirstName,
            r.RequesterUser.LastName,
            r.RequesterUser.PhotoKey,
            r.PayerUserId,
            r.PayerUser.FirstName,
            r.PayerUser.LastName,
            r.PayerUser.PhotoKey,
            r.Amount,
            r.Currency.Code,
            r.Note,
            r.Status,
            r.RejectionReason,
            r.CancellationReason,
            r.CreatedAt,
            r.RespondedAt,
            r.TransactionId);

    // Smjer i druga strana zavise od toga ko gleda, pa projekcija dobija prijavljenog korisnika. I dalje je jedan upit
    private static Expression<Func<MoneyRequest, MoneyRequestResponse>> ToResponse(int userId) => r => new MoneyRequestResponse(
        r.Id,
        r.RequesterUserId == userId ? TransactionDirection.Sent : TransactionDirection.Received,
        r.RequesterUserId == userId ? r.PayerUserId : r.RequesterUserId,
        r.RequesterUserId == userId ? r.PayerUser.FirstName : r.RequesterUser.FirstName,
        r.RequesterUserId == userId ? r.PayerUser.LastName : r.RequesterUser.LastName,
        r.RequesterUserId == userId ? r.PayerUser.PhotoKey : r.RequesterUser.PhotoKey,
        r.Amount,
        r.CurrencyId,
        r.Currency.Code,
        r.Note,
        r.Status,
        r.RejectionReason,
        r.CancellationReason,
        r.CreatedAt,
        r.RespondedAt,
        r.TransactionId);
}
