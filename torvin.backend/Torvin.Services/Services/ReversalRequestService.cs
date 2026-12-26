using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;
using Torvin.Services.StateMachines;

namespace Torvin.Services.Services;

public interface IReversalRequestService
{
    Task<ReversalRequestResponse> CreateAsync(int transactionId, ReversalRequestInsertRequest request,
        CancellationToken cancellationToken = default);

    Task<PagedResult<ReversalRequestResponse>> GetMineAsync(ReversalRequestSearchObject search,
        CancellationToken cancellationToken = default);

    Task<ReversalRequestResponse> CancelAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<ReversalRequestResponse>> GetAllAsync(AdminReversalRequestSearchObject search,
        CancellationToken cancellationToken = default);

    Task<ReversalRequestDetailResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<ReversalRequestDetailResponse> RejectAsync(int id, ReversalRejectRequest request,
        CancellationToken cancellationToken = default);
}

// Zahtjevi za poništenje bez pomjeranja novca: podnošenje i otkazivanje (korisnik), liste, detalj i odbijanje (admin).
// Svaki prelaz ide kroz ReversalRequestStateMachine i ostavlja audit zapis u istom snimanju. Odbijanje poslije
// snimanja šalje odluku Workeru i email podnosiocu (ReversalDecisionMessages). Odobravanje knjiži
// korektivnu transakciju, pa je u TransactionService.ApproveReversalAsync, u istoj DB transakciji s povratom
public sealed class ReversalRequestService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<ReversalRequestService> logger) : IReversalRequestService
{
    public const int MaxAgeDays = 30;

    public const string NotFound = "Zahtjev za poništenje nije pronađen.";
    public const string OnlySender = "Poništenje može tražiti samo pošiljalac transakcije.";
    public const string NotReversible = "Poništiti se može samo uspješan prenos ili plaćen zahtjev za novac.";
    public const string TooOld = "Poništenje se može tražiti najviše 30 dana od transakcije.";
    public const string AlreadyRequested = "Za ovu transakciju već postoji zahtjev za poništenje.";
    public const string Conflict = "Zahtjev je u međuvremenu promijenjen. Osvježite podatke i pokušajte ponovo.";

    // Prenos drugom korisniku i plaćen zahtjev za novac. Prenos između mojih kartica vraćam sam, korektivna transakcija
    // se ne poništava, a trajni nalozi imaju svoja pravila
    private static readonly string[] ReversibleTypes = [TransactionTypeCodes.Transfer, TransactionTypeCodes.MoneyRequest];

    public async Task<ReversalRequestResponse> CreateAsync(int transactionId, ReversalRequestInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Dužina se provjerava i poslije Trim, da razmaci ne prođu kao razlog
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length is < ReversalRequestInsertRequest.ReasonMinLength or > ReversalRequestInsertRequest.ReasonMaxLength)
        {
            throw ValidationException.ForField("reason", ReversalRequestInsertRequest.ReasonLengthMessage);
        }

        await context.EnsureUserActiveAsync(userId, cancellationToken);

        // Transakciju vide oba učesnika, pa primalac dobija razlog umjesto "nije pronađena"
        var transaction = await context.Transactions.AsNoTracking()
            .Where(t => t.Id == transactionId && (t.SenderUserId == userId || t.ReceiverUserId == userId))
            .Select(t => new
            {
                t.SenderUserId,
                t.ReferenceNumber,
                TypeCode = t.TransactionType.Code,
                StatusCode = t.TransactionStatus.Code,
                t.CreatedAt,
            })
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(TransactionService.NotFound);
        if (transaction.SenderUserId != userId)
        {
            throw new BusinessException(OnlySender);
        }

        if (!ReversibleTypes.Contains(transaction.TypeCode))
        {
            throw new BusinessException(NotReversible);
        }

        // Prije provjere statusa, da poništena transakcija dobije tačan razlog (već ima odobren zahtjev)
        if (await context.ReversalRequests.AnyAsync(r => r.TransactionId == transactionId
                && r.Status != ReversalRequestStatus.Cancelled, cancellationToken))
        {
            throw new BusinessException(AlreadyRequested);
        }

        if (transaction.StatusCode != TransactionStatusCodes.Completed)
        {
            throw new BusinessException(NotReversible);
        }

        if (transaction.CreatedAt < DateTime.UtcNow.AddDays(-MaxAgeDays))
        {
            throw new BusinessException(TooOld);
        }

        // Zahtjev i audit s njegovim Id-em su dva snimanja jedne akcije
        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        var reversal = new ReversalRequest
        {
            TransactionId = transactionId,
            RequestedByUserId = userId,
            Reason = reason,
        };
        context.ReversalRequests.Add(reversal);

        // Dva istovremena zahtjeva za istu transakciju: drugi odbije filtrirani unique indeks, s istom porukom
        await SaveAsync(AlreadyRequested, cancellationToken);
        audit.Add(AuditActions.ReversalRequested, nameof(ReversalRequest), reversal.Id, userId, null,
            new { Status = reversal.Status.ToString() },
            $"Zatraženo poništenje transakcije {transaction.ReferenceNumber}. Razlog: {reason}");
        await SaveAsync(Conflict, cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        logger.LogInformation("Zahtjev za poništenje {ReversalRequestId}: korisnik {UserId} traži poništenje transakcije {TransactionId}.",
            reversal.Id, userId, transactionId);
        return await Mine(userId).Where(r => r.Id == reversal.Id).Select(ToResponse).FirstAsync(cancellationToken);
    }

    public Task<PagedResult<ReversalRequestResponse>> GetMineAsync(ReversalRequestSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Filter(Mine(currentUser.UserId), search);
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(r => r.Transaction.ReferenceNumber.Contains(fts) || r.Reason.Contains(fts));
        }

        return Page(query, search, cancellationToken);
    }

    public async Task<ReversalRequestResponse> CancelAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        // Tuđi zahtjev daje isti odgovor kao nepostojeći, da se ne otkrije da postoji
        var reversal = await context.ReversalRequests
            .FirstOrDefaultAsync(r => r.Id == id && r.RequestedByUserId == userId, cancellationToken)
            ?? throw new NotFoundException(NotFound);

        ReversalRequestStateMachine.EnsureCanChange(reversal.Status, ReversalRequestStatus.Cancelled, ReversalActor.Requester);
        reversal.Status = ReversalRequestStatus.Cancelled;
        audit.Add(AuditActions.ReversalCancelled, nameof(ReversalRequest), reversal.Id, userId,
            new { Status = ReversalRequestStatus.Pending.ToString() }, new { Status = reversal.Status.ToString() },
            "Zahtjev za poništenje otkazan.");

        // Admin odlučuje dok korisnik otkazuje: Status je concurrency token, pa drugi upis ne uspijeva
        await SaveAsync(Conflict, cancellationToken);

        logger.LogInformation("Zahtjev za poništenje {ReversalRequestId} otkazao korisnik {UserId}.", reversal.Id, userId);
        return await Mine(userId).Where(r => r.Id == reversal.Id).Select(ToResponse).FirstAsync(cancellationToken);
    }

    public Task<PagedResult<ReversalRequestResponse>> GetAllAsync(AdminReversalRequestSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Filter(context.ReversalRequests.AsNoTracking(), search);
        if (search.UserId is not null)
        {
            query = query.Where(r => r.RequestedByUserId == search.UserId);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(r => r.Transaction.ReferenceNumber.Contains(fts) || r.Reason.Contains(fts)
                || r.RequestedByUser.FirstName.Contains(fts) || r.RequestedByUser.LastName.Contains(fts)
                || r.RequestedByUser.Username.Contains(fts));
        }

        return Page(query, search, cancellationToken);
    }

    public async Task<ReversalRequestDetailResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default) =>
        await GetDetailAsync(context, id, cancellationToken) ?? throw new NotFoundException(NotFound);

    public async Task<ReversalRequestDetailResponse> RejectAsync(int id, ReversalRejectRequest request,
        CancellationToken cancellationToken = default)
    {
        var adminId = currentUser.UserId;
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length is < ReversalRejectRequest.ReasonMinLength or > ReversalRejectRequest.ReasonMaxLength)
        {
            throw ValidationException.ForField("reason", ReversalRejectRequest.ReasonLengthMessage);
        }

        var reversal = await context.ReversalRequests.FirstOrDefaultAsync(r => r.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);

        ReversalRequestStateMachine.EnsureCanChange(reversal.Status, ReversalRequestStatus.Rejected, ReversalActor.Admin);
        reversal.Status = ReversalRequestStatus.Rejected;
        reversal.DecidedByUserId = adminId;
        reversal.DecidedAt = DateTime.UtcNow;
        reversal.DecisionReason = reason;
        audit.Add(AuditActions.ReversalRejected, nameof(ReversalRequest), reversal.Id, adminId,
            new { Status = ReversalRequestStatus.Pending.ToString() },
            new { Status = reversal.Status.ToString(), DecisionReason = reason },
            $"Zahtjev za poništenje odbijen. Razlog: {reason}");
        await SaveAsync(Conflict, cancellationToken);

        logger.LogInformation("Zahtjev za poništenje {ReversalRequestId} odbio administrator {AdminUserId}.", reversal.Id, adminId);
        await ReversalDecisionMessages.PublishAsync(context, publisher, logger, reversal.Id, cancellationToken);
        return await GetByIdAsync(reversal.Id, cancellationToken);
    }

    // Admin detalj za master-details. Koristi ga i odobravanje u TransactionService, pa prima context. Dva upita bez
    // N+1: red zahtjeva (ista projekcija kao lista) i originalna transakcija s odlukom
    public static async Task<ReversalRequestDetailResponse?> GetDetailAsync(TorvinDbContext context, int id,
        CancellationToken cancellationToken)
    {
        var request = await context.ReversalRequests.AsNoTracking()
            .Where(r => r.Id == id)
            .Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken);
        if (request is null)
        {
            return null;
        }

        var rest = await context.ReversalRequests.AsNoTracking()
            .Where(r => r.Id == id)
            .Select(r => new
            {
                Transaction = new ReversalTransactionResponse(
                    r.Transaction.Id,
                    r.Transaction.ReferenceNumber,
                    r.Transaction.Amount,
                    r.Transaction.Currency.Code,
                    r.Transaction.TransactionType.Code,
                    r.Transaction.TransactionType.Name,
                    r.Transaction.TransactionStatus.Code,
                    r.Transaction.TransactionStatus.Name,
                    r.Transaction.Note,
                    r.Transaction.SenderUserId,
                    r.Transaction.SenderUser.FirstName,
                    r.Transaction.SenderUser.LastName,
                    r.Transaction.SenderUser.PhotoKey,
                    r.Transaction.SenderCard != null ? r.Transaction.SenderCard.Last4Digits : null,
                    r.Transaction.ReceiverUserId,
                    r.Transaction.ReceiverUser.FirstName,
                    r.Transaction.ReceiverUser.LastName,
                    r.Transaction.ReceiverUser.PhotoKey,
                    r.Transaction.ReceiverCard != null ? r.Transaction.ReceiverCard.Last4Digits : null,
                    r.Transaction.CreatedAt),
                CorrectiveReference = r.CorrectiveTransaction != null ? r.CorrectiveTransaction.ReferenceNumber : null,
                DecidedByFirstName = r.DecidedByUser != null ? r.DecidedByUser.FirstName : null,
                DecidedByLastName = r.DecidedByUser != null ? r.DecidedByUser.LastName : null,
                DecidedByPhotoKey = r.DecidedByUser != null ? r.DecidedByUser.PhotoKey : null,
                IsDeciderSystemAdmin = r.DecidedByUser != null && r.DecidedByUser.Role.Name == AppRoles.SystemAdmin,
            })
            .FirstAsync(cancellationToken);

        return new ReversalRequestDetailResponse(request, rest.Transaction, rest.CorrectiveReference,
            rest.DecidedByFirstName, rest.DecidedByLastName, rest.DecidedByPhotoKey,
            rest.IsDeciderSystemAdmin);
    }

    // Snimanje prelaza ili novog zahtjeva. Konflikt (concurrency token ili unique indeks) dobija poruku umjesto greške
    // servera, a transakcija se vraća jer Commit nije pozvan
    private async Task SaveAsync(string conflictMessage, CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(conflictMessage);
        }
    }

    // Token blokiranog korisnika važi do isteka, pa se račun provjerava prije svake izmjene
    // Moji zahtjevi: oni koje sam podnio
    private IQueryable<ReversalRequest> Mine(int userId) =>
        context.ReversalRequests.AsNoTracking().Where(r => r.RequestedByUserId == userId);

    private static IQueryable<ReversalRequest> Filter(IQueryable<ReversalRequest> query, ReversalRequestSearchObject search)
    {
        if (search.DateFrom > search.DateTo)
        {
            throw ValidationException.ForField("dateTo", TransactionService.DateRangeInvalid);
        }

        if (search.Status is not null)
        {
            query = query.Where(r => r.Status == search.Status);
        }

        if (search.TransactionId is not null)
        {
            query = query.Where(r => r.TransactionId == search.TransactionId);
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

        return query;
    }

    private static Task<PagedResult<ReversalRequestResponse>> Page(IQueryable<ReversalRequest> query,
        ReversalRequestSearchObject search, CancellationToken cancellationToken) =>
        query
            .OrderByDescending(r => r.CreatedAt)
            .ThenByDescending(r => r.Id)
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);

    private static readonly Expression<Func<ReversalRequest, ReversalRequestResponse>> ToResponse = r =>
        new ReversalRequestResponse(
            r.Id,
            r.TransactionId,
            r.Transaction.ReferenceNumber,
            r.Transaction.Amount,
            r.Transaction.Currency.Code,
            r.RequestedByUserId,
            r.RequestedByUser.FirstName,
            r.RequestedByUser.LastName,
            r.RequestedByUser.PhotoKey,
            r.Reason,
            r.Status,
            r.DecisionReason,
            r.CreatedAt,
            r.DecidedAt,
            r.CorrectiveTransactionId);
}
