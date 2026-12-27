using Mapster;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

// Kreiranje, izmjena i brisanje, uz audit zapis. Konkretan servis dodaje samo svoja pravila u Before* metode
public abstract class BaseCRUDService<TModel, TSearch, TEntity, TInsert, TUpdate>(
    TorvinDbContext context,
    ReferenceDataCache cache,
    ICurrentUserService currentUser,
    IAuditService audit,
    ILogger logger)
    : BaseReadService<TModel, TSearch, TEntity>(context, cache), ICRUDService<TModel, TSearch, TInsert, TUpdate>
    where TModel : class
    where TSearch : BaseSearchObject
    where TEntity : BaseEntity
{
    private const string DuplicateMessage = "Zapis s istim nazivom ili kodom već postoji.";
    private const string NameProperty = "Name";
    private const string InUseMessage = "Zapis se koristi i ne može se obrisati.";

    // "Valuta", "Tip kartice": početak poruke o zauzetom nazivu
    protected abstract string Title { get; }

    public async Task<TModel> InsertAsync(TInsert request, CancellationToken cancellationToken = default)
    {
        await BeforeInsertAsync(request, cancellationToken);
        // Mapster vraća null samo za null izvor, a request iz controllera nikad nije null
        var entity = request.Adapt<TEntity>()!;
        await SetUniqueNameAsync(entity, cancellationToken);
        await using (var transaction = await Context.Database.BeginTransactionAsync(cancellationToken))
        {
            Context.Add(entity);
            await SaveAsync(entity, DuplicateMessage, cancellationToken);
            // Zapis pokazuje na ID, koji postoji tek poslije snimanja
            AddAudit(AuditActions.ReferenceCreated, entity, null, Values(entity));
            await Context.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        Cache.Invalidate(EntityName);
        return entity.Adapt<TModel>();
    }

    public async Task<TModel> UpdateAsync(int id, TUpdate request, CancellationToken cancellationToken = default)
    {
        var entity = await FindAsync(id, cancellationToken);
        await BeforeUpdateAsync(id, request, cancellationToken);
        request.Adapt(entity);
        await SetUniqueNameAsync(entity, cancellationToken);
        var changed = Context.Entry(entity).Properties
            .Where(p => p.IsModified && !Equals(p.OriginalValue, p.CurrentValue)).ToList();
        if (changed.Count > 0)
        {
            AddAudit(AuditActions.ReferenceUpdated, entity,
                changed.ToDictionary(p => p.Metadata.Name, p => p.OriginalValue),
                changed.ToDictionary(p => p.Metadata.Name, p => p.CurrentValue));
        }

        await SaveAsync(entity, DuplicateMessage, cancellationToken);
        Cache.Invalidate(EntityName);
        return entity.Adapt<TModel>();
    }

    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var entity = await FindAsync(id, cancellationToken);
        await BeforeDeleteAsync(entity, cancellationToken);
        AddAudit(AuditActions.ReferenceDeleted, entity, Values(entity), null);
        Context.Remove(entity);
        await SaveAsync(entity, InUseMessage, cancellationToken);
        Cache.Invalidate(EntityName);
    }

    protected virtual Task BeforeInsertAsync(TInsert request, CancellationToken cancellationToken) => Task.CompletedTask;

    protected virtual Task BeforeUpdateAsync(int id, TUpdate request, CancellationToken cancellationToken) =>
        Task.CompletedTask;

    protected virtual Task BeforeDeleteAsync(TEntity entity, CancellationToken cancellationToken) => Task.CompletedTask;

    protected static void ThrowIfInUse(string subject, params (string Label, int Count)[] usages)
    {
        var used = usages.Where(usage => usage.Count > 0).Select(usage => $"{usage.Label}: {usage.Count}").ToList();
        if (used.Count > 0)
        {
            throw new BusinessException($"{subject} se koristi i ne može se obrisati ({string.Join(", ", used)}).");
        }
    }

    private async Task<TEntity> FindAsync(int id, CancellationToken cancellationToken) =>
        await Context.Set<TEntity>().FirstOrDefaultAsync(entity => entity.Id == id, cancellationToken)
        ?? throw new NotFoundException(NotFoundMessage);

    // Dva zapisa istog naziva se u padajućoj listi ne razlikuju, ni kad jedan ima razmak na početku
    private async Task SetUniqueNameAsync(TEntity entity, CancellationToken cancellationToken)
    {
        var name = NameOf(entity)?.Trim();
        Context.Entry(entity).Property(NameProperty).CurrentValue = name;
        if (await Context.Set<TEntity>().AnyAsync(
                other => EF.Property<string>(other, NameProperty) == name && other.Id != entity.Id, cancellationToken))
        {
            throw ValidationException.ForField("name", $"{Title} s nazivom {name} već postoji.");
        }
    }

    // Provjera prije snimanja ne pokriva dva istovremena zahtjeva, pa unique indeks i FK u bazi
    // odbiju drugi. Korisnik tada dobija istu poruku kao i kod provjere, a ne grešku servera
    private async Task SaveAsync(TEntity entity, string conflictMessage, CancellationToken cancellationToken)
    {
        try
        {
            await Context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException exception)
        {
            logger.LogWarning(exception, "Baza je odbila izmjenu {Entity} {EntityId}", EntityName, entity.Id);
            throw new BusinessException(conflictMessage);
        }
    }

    // Naziv stoji u opisu, jer izmjena samo opisa inače ne bi rekla koji je to zapis
    private void AddAudit(string action, TEntity entity, Dictionary<string, object?>? oldValues,
        Dictionary<string, object?>? newValues) =>
        audit.Add(action, EntityName, entity.Id, currentUser.UserId, oldValues, newValues,
            NameOf(entity));

    private string? NameOf(TEntity entity) => Context.Entry(entity).Property(NameProperty).CurrentValue as string;

    private Dictionary<string, object?> Values(TEntity entity) =>
        Context.Entry(entity).Properties
            .Where(p => p.Metadata.Name is not (nameof(BaseEntity.Id) or nameof(BaseEntity.CreatedAt) or nameof(BaseEntity.ModifiedAt)))
            .ToDictionary(p => p.Metadata.Name, p => p.CurrentValue);
}
