using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;

namespace Torvin.Services.Services;

public interface IAuditService
{
    void Add(string action, string entityType, int entityId, int? actorUserId, object? oldValues, object? newValues,
        string? description);

    Task<PagedResult<AuditLogResponse>> GetAllAsync(AuditLogSearchObject search, CancellationToken cancellationToken = default);
}

// Audit trag ključnih akcija (upute §7.2). Add samo doda zapis, a snima ga servis akcije zajedno sa svojim izmjenama,
// u istoj DB transakciji: ako akcija ne uspije, zapisa nema
public sealed class AuditService(TorvinDbContext context, IHttpContextAccessor accessor) : IAuditService
{
    // CorrelationIdMiddleware ovdje ostavi ID zahtjeva, da zapis bude povezan s logom istog zahtjeva
    public const string CorrelationIdItem = "CorrelationId";

    // Pozivalac šalje objekt samo s poljima koja je akcija promijenila, nikad cijeli entitet, pa u trag ne mogu
    // ući lozinke, kodovi ni tokeni
    public void Add(string action, string entityType, int entityId, int? actorUserId, object? oldValues,
        object? newValues, string? description)
    {
        context.AuditLogs.Add(new AuditLog
        {
            ActorUserId = actorUserId,
            Action = action,
            EntityType = entityType,
            EntityId = entityId,
            OldValues = Json(oldValues),
            NewValues = Json(newValues),
            Description = description,
            CorrelationId = accessor.HttpContext?.Items[CorrelationIdItem] as string,
        });
    }

    public Task<PagedResult<AuditLogResponse>> GetAllAsync(AuditLogSearchObject search,
        CancellationToken cancellationToken = default)
    {
        if (search.DateFrom > search.DateTo)
        {
            throw new ValidationException(new Dictionary<string, string[]>
            {
                ["dateTo"] = [TransactionService.DateRangeInvalid],
            });
        }

        var query = context.AuditLogs.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(search.Action))
        {
            query = query.Where(a => a.Action == search.Action);
        }

        if (search.ActorUserId is not null)
        {
            query = query.Where(a => a.ActorUserId == search.ActorUserId);
        }

        if (!string.IsNullOrWhiteSpace(search.EntityType))
        {
            query = query.Where(a => a.EntityType == search.EntityType);
        }

        if (search.EntityId is not null)
        {
            query = query.Where(a => a.EntityId == search.EntityId);
        }

        // CreatedAt je u UTC-u, a kraj perioda je isključiv, kao u historiji transakcija
        if (search.DateFrom is not null)
        {
            var from = search.DateFrom.Value.UtcDateTime;
            query = query.Where(a => a.CreatedAt >= from);
        }

        if (search.DateTo is not null)
        {
            var to = search.DateTo.Value.UtcDateTime;
            query = query.Where(a => a.CreatedAt < to);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(a => (a.Description != null && a.Description.Contains(fts))
                || (a.ActorUser != null && (a.ActorUser.FirstName.Contains(fts) || a.ActorUser.LastName.Contains(fts)
                    || a.ActorUser.Username.Contains(fts))));
        }

        return query
            .OrderByDescending(a => a.CreatedAt)
            .ThenByDescending(a => a.Id)
            .ToPagedResultAsync<AuditLog, AuditLogResponse>(search, cancellationToken);
    }

    private static string? Json(object? values) => values is null ? null : JsonSerializer.Serialize(values);
}
