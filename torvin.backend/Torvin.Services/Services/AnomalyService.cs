using Microsoft.EntityFrameworkCore;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;

namespace Torvin.Services.Services;

public interface IAnomalyService
{
    Task<PagedResult<AnomalyResponse>> GetAllAsync(AnomalySearchObject search, CancellationToken cancellationToken = default);
}

// Admin pregled anomalija koje je izračunao Worker. Samo čitanje, najviši skor prvi
public sealed class AnomalyService(TorvinDbContext context) : IAnomalyService
{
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
                || a.Transaction.SenderUser.FirstName.Contains(fts) || a.Transaction.SenderUser.LastName.Contains(fts));
        }

        return query.OrderByDescending(a => a.Score).ThenByDescending(a => a.Id)
            .Select(a => new AnomalyResponse(a.Id, a.TransactionId, a.Transaction.ReferenceNumber,
                a.Transaction.SenderUserId, a.Transaction.SenderUser.FirstName, a.Transaction.SenderUser.LastName,
                a.Transaction.ReceiverUser.FirstName, a.Transaction.ReceiverUser.LastName, a.Transaction.Amount,
                a.Transaction.Currency.Code, a.Transaction.CreatedAt, a.Score, a.AmountScore, a.FrequencyScore, a.TimeScore,
                a.RecipientScore, a.IsAnomaly, a.CreatedAt))
            .ToPagedResultAsync(search, cancellationToken);
    }
}
