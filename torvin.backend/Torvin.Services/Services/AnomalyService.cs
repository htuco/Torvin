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
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface IAnomalyService
{
    Task<PagedResult<AnomalyResponse>> GetAllAsync(AnomalySearchObject search, CancellationToken cancellationToken = default);

    Task<AnomalyResponse> ReviewAsync(int id, AnomalyReviewRequest request, CancellationToken cancellationToken = default);
}

// Admin pregled anomalija koje je izračunao Worker, najviši skor prvi. Ishod pregleda ne mijenja skor ni oznaku i ne
// blokira ništa: sumnjivu karticu admin blokira sam, na njenim detaljima
public sealed class AnomalyService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IAuditService audit,
    ILogger<AnomalyService> logger) : IAnomalyService
{
    public const string NotFound = "Anomalija nije pronađena.";
    public const string NotFlagged = "Pregledaju se samo transakcije označene kao anomalija.";
    public const string AlreadyReviewed = "Transakcija je već pregledana. Osvježite podatke.";

    private static readonly Expression<Func<TransactionAnomaly, AnomalyResponse>> ToResponse = a => new AnomalyResponse(
        a.Id, a.TransactionId, a.Transaction.ReferenceNumber, a.Transaction.SenderUserId, a.Transaction.SenderCardId,
        a.Transaction.SenderUser.FirstName, a.Transaction.SenderUser.LastName, a.Transaction.SenderUser.PhotoKey,
        a.Transaction.ReceiverUser.FirstName, a.Transaction.ReceiverUser.LastName, a.Transaction.ReceiverUser.PhotoKey,
        a.Transaction.Amount, a.Transaction.Currency.Code, a.Transaction.CreatedAt,
        a.Score, a.AmountScore, a.FrequencyScore, a.TimeScore, a.RecipientScore, a.IsAnomaly, a.CreatedAt, a.ReviewOutcome,
        a.ReviewNote, a.ReviewedAt, a.ReviewedByUser == null ? null : a.ReviewedByUser.FirstName,
        a.ReviewedByUser == null ? null : a.ReviewedByUser.LastName,
        a.ReviewedByUser == null ? null : a.ReviewedByUser.PhotoKey,
        a.ReviewedByUser != null && a.ReviewedByUser.Role.Name == AppRoles.SystemAdmin);

    public Task<PagedResult<AnomalyResponse>> GetAllAsync(AnomalySearchObject search,
        CancellationToken cancellationToken = default)
    {
        if (search.DateFrom > search.DateTo)
        {
            throw ValidationException.ForField("dateTo", TransactionService.DateRangeInvalid);
        }

        var query = context.TransactionAnomalies.AsNoTracking();
        if (search.IsAnomaly)
        {
            query = query.Where(a => a.IsAnomaly);
        }

        // Ispod praga se ne pregleda, pa takva transakcija ni ne čeka
        if (search.Reviewed is not null)
        {
            query = search.Reviewed.Value
                ? query.Where(a => a.ReviewOutcome != null)
                : query.Where(a => a.IsAnomaly && a.ReviewOutcome == null);
        }

        if (search.MinScore is not null)
        {
            query = query.Where(a => a.Score >= search.MinScore);
        }

        if (search.UserId is not null)
        {
            query = query.Where(a => a.Transaction.SenderUserId == search.UserId);
        }

        // Period je vrijeme transakcije, u UTC-u
        if (search.DateFrom is not null)
        {
            var from = search.DateFrom.Value.UtcDateTime;
            query = query.Where(a => a.Transaction.CreatedAt >= from);
        }

        if (search.DateTo is not null)
        {
            var to = search.DateTo.Value.UtcDateTime;
            query = query.Where(a => a.Transaction.CreatedAt < to);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(a => a.Transaction.ReferenceNumber.Contains(fts)
                || (a.Transaction.SenderUser.FirstName + " " + a.Transaction.SenderUser.LastName).Contains(fts));
        }

        return query.OrderByDescending(a => a.Score).ThenByDescending(a => a.Id)
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<AnomalyResponse> ReviewAsync(int id, AnomalyReviewRequest request,
        CancellationToken cancellationToken = default)
    {
        var outcome = request.Outcome ?? throw ValidationException.ForField("outcome", AnomalyReviewRequest.OutcomeRequired);
        var note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim();
        if (note is null && outcome == AnomalyReviewOutcome.Suspicious)
        {
            throw ValidationException.ForField("note", AnomalyReviewRequest.NoteRequiredMessage);
        }

        if (note is not null && note.Length is < AnomalyReviewRequest.NoteMinLength or > AnomalyReviewRequest.NoteMaxLength)
        {
            throw ValidationException.ForField("note", AnomalyReviewRequest.NoteLengthMessage);
        }

        var anomaly = await context.TransactionAnomalies.FirstOrDefaultAsync(a => a.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        if (!anomaly.IsAnomaly)
        {
            throw new BusinessException(NotFlagged);
        }

        if (anomaly.ReviewOutcome is not null)
        {
            throw new BusinessException(AlreadyReviewed);
        }

        var userId = currentUser.UserId;
        anomaly.ReviewOutcome = outcome;
        anomaly.ReviewNote = note;
        anomaly.ReviewedAt = DateTime.UtcNow;
        anomaly.ReviewedByUserId = userId;
        audit.Add(AuditActions.AnomalyReviewed, nameof(TransactionAnomaly), anomaly.Id, userId, null,
            new { ReviewOutcome = outcome.ToString(), ReviewNote = note }, "Administrator je pregledao označenu transakciju.");

        // Dva istovremena pregleda: ReviewOutcome je concurrency token, pa drugi upis ne uspijeva
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new BusinessException(AlreadyReviewed);
        }

        logger.LogInformation("Anomalija {AnomalyId} je pregledana: {Outcome}, admin {UserId}.", id, outcome, userId);
        return await context.TransactionAnomalies.AsNoTracking().Where(a => a.Id == id).Select(ToResponse)
            .FirstAsync(cancellationToken);
    }
}
