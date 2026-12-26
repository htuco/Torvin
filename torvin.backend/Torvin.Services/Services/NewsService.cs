using System.Linq.Expressions;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Images;
using Torvin.Services.Security;

namespace Torvin.Services.Services;

public interface INewsService
{
    Task<PagedResult<NewsResponse>> GetPublishedAsync(NewsSearchObject search, CancellationToken cancellationToken = default);

    Task<NewsResponse> GetPublishedByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<NewsResponse>> GetAllAsync(AdminNewsSearchObject search, CancellationToken cancellationToken = default);

    Task<NewsResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<NewsResponse> CreateAsync(NewsRequest request, IFormFile? image, CancellationToken cancellationToken = default);

    Task<NewsResponse> UpdateAsync(int id, NewsRequest request, IFormFile? image,
        CancellationToken cancellationToken = default);

    Task DeleteAsync(int id, CancellationToken cancellationToken = default);

    Task<NewsImage> GetImageAsync(int id, CancellationToken cancellationToken = default);
}

public sealed record NewsImage(byte[] Data, string ContentType);

// Obavijesti administracije. Korisnik vidi samo objavljene (PublishedAt je prošao), a admin i zakazane. Notifikaciju o
// objavi ne šalje API nego zakazivač u Workeru, kad objavi dođe vrijeme, pa objava odmah i zakazana idu istim putem
public sealed class NewsService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IOptions<NewsImageOptions> imageOptions,
    IAuditService audit,
    ILogger<NewsService> logger) : INewsService
{
    public const int MaxPublishDaysAhead = 365;

    public const string NotFound = "Obavijest nije pronađena.";
    public const string WrittenBySystemAdmin = "Obavijest je objavio administrator sistema, pa je mijenja samo on.";
    public const string TitleRequired = "Naslov je obavezan.";
    public const string ContentRequired = "Tekst je obavezan.";
    public const string PublishedAtInPast = "Datum objave mora biti u budućnosti. Za objavu odmah ostavite datum prazan.";
    public const string PublishedAtTooFar = "Objava se može zakazati najviše godinu dana unaprijed.";
    public const string PublishedAtLocked = "Datum objave se ne mijenja kad je obavijest već objavljena.";

    public async Task<PagedResult<NewsResponse>> GetPublishedAsync(NewsSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var page = await PageAsync(
            Filter(Published(DateTime.UtcNow), search).OrderByDescending(n => n.PublishedAt).ThenByDescending(n => n.Id),
            search, cancellationToken);
        return page with { Items = page.Items.Select(WithoutAuthorPhoto).ToList() };
    }

    public async Task<NewsResponse> GetPublishedByIdAsync(int id, CancellationToken cancellationToken = default) =>
        WithoutAuthorPhoto(await SingleAsync(Published(DateTime.UtcNow).Where(n => n.Id == id), cancellationToken));

    public Task<PagedResult<NewsResponse>> GetAllAsync(AdminNewsSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var now = DateTime.UtcNow;
        var query = Filter(context.News.AsNoTracking(), search);
        if (search.IsPublished is not null)
        {
            query = search.IsPublished.Value
                ? query.Where(n => n.PublishedAt <= now)
                : query.Where(n => n.PublishedAt > now);
        }

        // Adminu je prva zadnja dodana. Po datumu objave bi objava odmah bila ispod ranije zakazanih
        return PageAsync(query.OrderByDescending(n => n.Id), search, cancellationToken);
    }

    public async Task<NewsResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default) =>
        await SingleAsync(context.News.AsNoTracking().Where(n => n.Id == id), cancellationToken);

    public async Task<NewsResponse> CreateAsync(NewsRequest request, IFormFile? image,
        CancellationToken cancellationToken = default)
    {
        var (title, content) = ValidText(request);
        var publishedAt = ValidPublishedAt(request.PublishedAt, DateTime.UtcNow);
        var (data, contentType) = await ImageUpload.ReadAsync(image, imageOptions.Value.MaxBytes, cancellationToken);

        var news = new News
        {
            AuthorUserId = currentUser.UserId,
            Title = title,
            Content = content,
            Image = data,
            ImageContentType = contentType,
            PublishedAt = publishedAt,
        };
        await using (var transaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            context.News.Add(news);
            await context.SaveChangesAsync(cancellationToken);
            // Zapis pokazuje na ID, koji postoji tek poslije snimanja
            audit.Add(AuditActions.NewsCreated, nameof(News), news.Id, currentUser.UserId, null,
                new { news.Title, news.PublishedAt }, title);
            await context.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }

        logger.LogInformation("Obavijest {NewsId} je kreirana, objava {PublishedAt}.", news.Id, publishedAt);
        return await GetByIdAsync(news.Id, cancellationToken);
    }

    public async Task<NewsResponse> UpdateAsync(int id, NewsRequest request, IFormFile? image,
        CancellationToken cancellationToken = default)
    {
        var news = await context.News.FirstOrDefaultAsync(n => n.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        await EnsureMayChangeAsync(news, cancellationToken);

        var (title, content) = ValidText(request);
        var now = DateTime.UtcNow;
        var oldTitle = news.Title;
        var oldPublishedAt = news.PublishedAt;
        var changed = new List<string>();

        // Objavljenu su korisnici već vidjeli i dobili notifikaciju, pa se ne može ni sakriti ni objaviti drugi put.
        // Forma šalje i nepromijenjen datum, pa smeta samo drugačiji
        if (news.PublishedAt <= now)
        {
            if (request.PublishedAt is not null && ToUtc(request.PublishedAt.Value) != news.PublishedAt)
            {
                throw ValidationException.ForField("publishedAt", PublishedAtLocked);
            }
        }
        else
        {
            news.PublishedAt = ValidPublishedAt(request.PublishedAt, now);
        }

        // Bez nove slike ostaje stara
        if (image is not null)
        {
            (news.Image, news.ImageContentType) =
                await ImageUpload.ReadAsync(image, imageOptions.Value.MaxBytes, cancellationToken);
            changed.Add("slika");
        }

        // Tekst i slika su predugi za trag, pa se samo navede da su promijenjeni
        if (news.Content != content)
        {
            changed.Add("tekst");
        }

        news.Title = title;
        news.Content = content;
        var oldValues = new Dictionary<string, object>();
        var newValues = new Dictionary<string, object>();
        if (oldTitle != title)
        {
            (oldValues[nameof(News.Title)], newValues[nameof(News.Title)]) = (oldTitle, title);
        }

        if (oldPublishedAt != news.PublishedAt)
        {
            (oldValues[nameof(News.PublishedAt)], newValues[nameof(News.PublishedAt)]) = (oldPublishedAt, news.PublishedAt);
        }

        // Naslov stoji u opisu, jer izmjena samo teksta ili slike inače ne bi rekla koja je to obavijest
        if (changed.Count > 0 || newValues.Count > 0)
        {
            audit.Add(AuditActions.NewsUpdated, nameof(News), id, currentUser.UserId, oldValues, newValues,
                changed.Count == 0 ? title : $"{title}. Promijenjeno: {string.Join(", ", changed)}.");
        }

        await context.SaveChangesAsync(cancellationToken);

        logger.LogInformation("Obavijest {NewsId} je izmijenjena.", id);
        return await GetByIdAsync(id, cancellationToken);
    }

    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var news = await context.News.FirstOrDefaultAsync(n => n.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        await EnsureMayChangeAsync(news, cancellationToken);

        // SoftDeleteInterceptor briše mekano. Notifikacije o njoj ostaju, a detalji tada vraćaju 404
        audit.Add(AuditActions.NewsDeleted, nameof(News), id, currentUser.UserId, new { news.Title, news.PublishedAt }, null,
            news.Title);
        context.News.Remove(news);
        await context.SaveChangesAsync(cancellationToken);

        logger.LogInformation("Obavijest {NewsId} je obrisana.", id);
    }

    public async Task<NewsImage> GetImageAsync(int id, CancellationToken cancellationToken = default)
    {
        // Admin vidi sliku i zakazane objave (forma i tabela na desktopu), a korisnik samo objavljene
        var query = AppRoles.IsAdministrator(currentUser.Role) ? context.News.AsNoTracking() : Published(DateTime.UtcNow);

        return await query.Where(n => n.Id == id)
            .Select(n => new NewsImage(n.Image, n.ImageContentType))
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
    }

    public static string ImageUrl(int id, DateTime modifiedAt) => $"/news/{id}/image?v={modifiedAt.Ticks}";

    private async Task EnsureMayChangeAsync(News news, CancellationToken cancellationToken)
    {
        if (currentUser.Role != AppRoles.SystemAdmin && await context.Users.AnyAsync(
            u => u.Id == news.AuthorUserId && u.Role.Name == AppRoles.SystemAdmin, cancellationToken))
        {
            throw new ForbiddenException(WrittenBySystemAdmin);
        }
    }

    private IQueryable<News> Published(DateTime now) => context.News.AsNoTracking().Where(n => n.PublishedAt <= now);

    private static IQueryable<News> Filter(IQueryable<News> query, NewsSearchObject search)
    {
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(n => n.Title.Contains(fts));
        }

        return query;
    }

    // Korisnik ne vidi autora, pa ne dobija ni ključ slike administratora
    private static NewsResponse WithoutAuthorPhoto(NewsResponse news) => news with { AuthorPhotoKey = null };

    // Lista i detalji čitaju red bez slike, a URL slike se sastavlja poslije upita, jer SQL ne prevodi Ticks
    private static async Task<PagedResult<NewsResponse>> PageAsync(IOrderedQueryable<News> query, BaseSearchObject search,
        CancellationToken cancellationToken)
    {
        var page = await query.Select(ToRow(DateTime.UtcNow)).ToPagedResultAsync(search, cancellationToken);

        return new PagedResult<NewsResponse>(page.Items.Select(ToResponse).ToList(), page.TotalCount, page.Page,
            page.PageSize);
    }

    private static async Task<NewsResponse> SingleAsync(IQueryable<News> query, CancellationToken cancellationToken)
    {
        var row = await query.Select(ToRow(DateTime.UtcNow)).FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
        return ToResponse(row);
    }

    private static Expression<Func<News, NewsRow>> ToRow(DateTime now) => n => new NewsRow(
        n.Id, n.Title, n.Content, n.PublishedAt, n.PublishedAt <= now, n.ModifiedAt,
        n.AuthorUser.FirstName + " " + n.AuthorUser.LastName, n.AuthorUser.PhotoKey, n.AuthorUser.Role.Name == AppRoles.SystemAdmin);

    private static NewsResponse ToResponse(NewsRow row) => new(row.Id, row.Title, row.Content,
        ImageUrl(row.Id, row.ModifiedAt), row.PublishedAt, row.IsPublished, row.AuthorName,
        row.AuthorPhotoKey, row.IsAuthorSystemAdmin);

    private static (string Title, string Content) ValidText(NewsRequest request)
    {
        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi bez validacije modela
        var title = request.Title?.Trim() ?? "";
        var content = request.Content?.Trim() ?? "";
        if (title.Length == 0)
        {
            throw ValidationException.ForField("title", TitleRequired);
        }

        if (content.Length == 0)
        {
            throw ValidationException.ForField("content", ContentRequired);
        }

        return (title, content);
    }

    // Prazan datum znači objavu odmah. Zadat datum mora biti u budućnosti, jer objava "unazad" nema smisla
    private static DateTime ValidPublishedAt(DateTime? requested, DateTime now)
    {
        if (requested is null)
        {
            return now;
        }

        var publishedAt = ToUtc(requested.Value);
        if (publishedAt <= now)
        {
            throw ValidationException.ForField("publishedAt", PublishedAtInPast);
        }

        if (publishedAt > now.AddDays(MaxPublishDaysAhead))
        {
            throw ValidationException.ForField("publishedAt", PublishedAtTooFar);
        }

        return publishedAt;
    }

    private static DateTime ToUtc(DateTime value) => DateTime.SpecifyKind(value.ToUniversalTime(), DateTimeKind.Utc);

    private sealed record NewsRow(int Id, string Title, string Content, DateTime PublishedAt, bool IsPublished,
        DateTime ModifiedAt, string AuthorName, string? AuthorPhotoKey, bool IsAuthorSystemAdmin);
}
