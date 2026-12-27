using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Images;
using Torvin.Services.Security;
using Torvin.Services.Services;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

public class NewsServiceTests
{
    private sealed class TestCurrentUser(int userId, string role) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role { get; } = role;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static async Task<(TorvinDbContext Context, NewsService Admin, NewsService User)> SetupAsync()
    {
        var context = await NewContextAsync();
        var admin = await TestUsers.AddAsync(context, "admin", AppRoles.Admin);
        var user = await TestUsers.AddAsync(context, "korisnik", AppRoles.User);
        return (context, Service(context, admin.Id, AppRoles.Admin), Service(context, user.Id, AppRoles.User));
    }

    private static NewsService Service(TorvinDbContext context, int userId, string role) =>
        new(context, new TestCurrentUser(userId, role), Options.Create(new NewsImageOptions { MaxBytes = TestImages.MaxBytes }),
            new AuditService(context, new HttpContextAccessor()), NullLogger<NewsService>.Instance);

    private static NewsRequest Request(string title = "Naslov", DateTime? publishedAt = null) =>
        new() { Title = title, Content = "Tekst obavijesti", PublishedAt = publishedAt };

    private static async Task<string> ImageErrorAsync(Func<Task> action)
    {
        var exception = await Assert.ThrowsAsync<ValidationException>(action);
        return Assert.Single(exception.Errors[ImageUpload.Field]);
    }

    [Fact]
    public async Task NewsOfSystemAdministrator_IsChangedOnlyByHim_ButHeMayChangeAny()
    {
        var (context, admin, _) = await SetupAsync();
        var systemUser = await TestUsers.AddAsync(context, "sistem", AppRoles.SystemAdmin);
        var system = Service(context, systemUser.Id, AppRoles.SystemAdmin);
        var image = () => TestImages.File(TestImages.Png(), "image/png", "slika.png");

        var protectedNews = await system.CreateAsync(Request(), image());
        Assert.True(protectedNews.IsAuthorSystemAdmin);
        Assert.Equal(NewsService.WrittenBySystemAdmin, (await Assert.ThrowsAsync<ForbiddenException>(
            () => admin.UpdateAsync(protectedNews.Id, Request("Izmjena"), null))).Message);
        await Assert.ThrowsAsync<ForbiddenException>(() => admin.DeleteAsync(protectedNews.Id));
        Assert.Equal("Izmjena", (await system.UpdateAsync(protectedNews.Id, Request("Izmjena"), null)).Title);

        var ordinary = await admin.CreateAsync(Request(), image());
        Assert.False(ordinary.IsAuthorSystemAdmin);
        await system.DeleteAsync(ordinary.Id);
    }

    [Fact]
    public async Task CreateUpdateAndDelete_AreAudited_WithoutTextAndImage()
    {
        var (context, admin, _) = await SetupAsync();
        var news = await admin.CreateAsync(Request(), TestImages.File(TestImages.Png(), "image/png", "slika.png"));
        await admin.UpdateAsync(news.Id, Request(), null);
        await admin.UpdateAsync(news.Id, new NewsRequest { Title = "Novi naslov", Content = "Povjerljiv tekst" }, null);
        await admin.DeleteAsync(news.Id);

        var logs = await context.AuditLogs.AsNoTracking().OrderBy(a => a.Id).ToListAsync();
        // Snimanje bez ijedne izmjene ne ostavlja zapis
        Assert.Equal([AuditActions.NewsCreated, AuditActions.NewsUpdated, AuditActions.NewsDeleted], logs.Select(a => a.Action));
        Assert.All(logs, a => Assert.Equal(news.Id, a.EntityId));
        Assert.Contains("Novi naslov", logs[1].NewValues);
        Assert.DoesNotContain(nameof(News.PublishedAt), logs[1].NewValues);
        Assert.Equal("Novi naslov. Promijenjeno: tekst.", logs[1].Description);
        Assert.Equal(("Naslov", "Novi naslov"), (logs[0].Description, logs[2].Description));
        Assert.DoesNotContain(logs, a => $"{a.OldValues}{a.NewValues}".Contains("Povjerljiv"));
    }

    [Fact]
    public async Task FakeImage_TextNamedPng_IsRejected()
    {
        var (_, admin, _) = await SetupAsync();

        var error = await ImageErrorAsync(() =>
            admin.CreateAsync(Request(), TestImages.File(TestImages.Text(), "image/png", "lazna.png")));

        Assert.Equal(ImageUpload.ImageInvalid, error);
    }

    [Fact]
    public async Task PngDeclaredAsJpeg_IsRejected()
    {
        var (_, admin, _) = await SetupAsync();

        var error = await ImageErrorAsync(() => admin.CreateAsync(Request(), TestImages.File(TestImages.Png(), "image/jpeg")));

        Assert.Equal(ImageUpload.ImageInvalid, error);
    }

    [Fact]
    public async Task MissingAndTooLargeImage_AreRejected()
    {
        var (_, admin, _) = await SetupAsync();

        Assert.Equal(ImageUpload.ImageRequired, await ImageErrorAsync(() => admin.CreateAsync(Request(), null)));

        var tooLarge = new byte[TestImages.MaxBytes + 1];
        TestImages.Png().CopyTo(tooLarge, 0);
        var error = await ImageErrorAsync(() => admin.CreateAsync(Request(), TestImages.File(tooLarge, "image/png")));
        Assert.Equal("Slika je prevelika. Najveća dozvoljena veličina je 0,2 MB.", error);
    }

    [Theory]
    [InlineData("png", "image/png")]
    [InlineData("jpeg", "image/jpeg")]
    [InlineData("webp", "image/webp")]
    public async Task ValidImage_IsStoredWithTypeFromBytes(string kind, string contentType)
    {
        var (context, admin, _) = await SetupAsync();
        var data = kind switch { "png" => TestImages.Png(), "jpeg" => TestImages.Jpeg(), _ => TestImages.WebP() };

        var created = await admin.CreateAsync(Request(), TestImages.File(data, contentType.ToUpperInvariant()));

        var news = await context.News.AsNoTracking().SingleAsync(n => n.Id == created.Id);
        Assert.Equal(contentType, news.ImageContentType);
        Assert.Equal(data, news.Image);
        Assert.True(created.IsPublished);
        Assert.Equal("Test admin", created.AuthorName);
        Assert.Equal(NewsService.ImageUrl(created.Id, news.ModifiedAt), created.ImageUrl);
    }

    [Fact]
    public async Task PublishedAtInPast_IsRejected_AndTooFarAhead()
    {
        var (_, admin, _) = await SetupAsync();
        var image = TestImages.File(TestImages.Png(), "image/png");

        var past = await Assert.ThrowsAsync<ValidationException>(() =>
            admin.CreateAsync(Request(publishedAt: DateTime.UtcNow.AddMinutes(-1)), image));
        var far = await Assert.ThrowsAsync<ValidationException>(() =>
            admin.CreateAsync(Request(publishedAt: DateTime.UtcNow.AddDays(NewsService.MaxPublishDaysAhead + 1)), image));

        Assert.Equal(NewsService.PublishedAtInPast, Assert.Single(past.Errors["publishedAt"]));
        Assert.Equal(NewsService.PublishedAtTooFar, Assert.Single(far.Errors["publishedAt"]));
    }

    [Fact]
    public async Task AuthorPhotoKey_GoesOnlyToAdministrators()
    {
        var (context, admin, user) = await SetupAsync();
        (await context.Users.SingleAsync(u => u.LastName == "admin")).PhotoKey = "autor";
        var created = await admin.CreateAsync(Request(), TestImages.File(TestImages.Png(), "image/png"));

        Assert.Equal("autor", created.AuthorPhotoKey);
        Assert.Equal("autor", Assert.Single((await admin.GetAllAsync(new AdminNewsSearchObject())).Items).AuthorPhotoKey);
        Assert.Null(Assert.Single((await user.GetPublishedAsync(new NewsSearchObject())).Items).AuthorPhotoKey);
        Assert.Null((await user.GetPublishedByIdAsync(created.Id)).AuthorPhotoKey);
    }

    [Fact]
    public async Task UserSeesOnlyPublished_AdminFiltersByState()
    {
        var (_, admin, user) = await SetupAsync();
        var published = await admin.CreateAsync(Request("Objavljena"), TestImages.File(TestImages.Png(), "image/png"));
        var scheduled = await admin.CreateAsync(Request("Zakazana", DateTime.UtcNow.AddDays(2)),
            TestImages.File(TestImages.Png(), "image/png"));
        var deleted = await admin.CreateAsync(Request("Obrisana"), TestImages.File(TestImages.Png(), "image/png"));
        await admin.DeleteAsync(deleted.Id);

        var visible = await user.GetPublishedAsync(new NewsSearchObject());
        Assert.Equal(published.Id, Assert.Single(visible.Items).Id);
        await Assert.ThrowsAsync<NotFoundException>(() => user.GetPublishedByIdAsync(scheduled.Id));
        await Assert.ThrowsAsync<NotFoundException>(() => user.GetPublishedByIdAsync(deleted.Id));

        Assert.Equal(2, (await admin.GetAllAsync(new AdminNewsSearchObject())).TotalCount);
        var onlyScheduled = await admin.GetAllAsync(new AdminNewsSearchObject { IsPublished = false });
        Assert.False(Assert.Single(onlyScheduled.Items).IsPublished);
        var byTitle = await admin.GetAllAsync(new AdminNewsSearchObject { Fts = "Objav" });
        Assert.Equal(published.Id, Assert.Single(byTitle.Items).Id);
    }

    [Fact]
    public async Task AdminList_NewestAddedFirst_PublicList_ByPublishDate()
    {
        var (context, admin, user) = await SetupAsync();
        var image = TestImages.File(TestImages.Png(), "image/png");
        var scheduled = await admin.CreateAsync(Request("Zakazana", DateTime.UtcNow.AddDays(2)), image);
        var older = await admin.CreateAsync(Request("Starija"), image);
        var latest = await admin.CreateAsync(Request("Zadnja dodana"), image);
        (await context.News.SingleAsync(n => n.Id == latest.Id)).PublishedAt = DateTime.UtcNow.AddDays(-3);
        await context.SaveChangesAsync();

        var all = await admin.GetAllAsync(new AdminNewsSearchObject());
        var published = await user.GetPublishedAsync(new NewsSearchObject());

        Assert.Equal([latest.Id, older.Id, scheduled.Id], all.Items.Select(n => n.Id));
        Assert.Equal([older.Id, latest.Id], published.Items.Select(n => n.Id));
    }

    [Fact]
    public async Task ImageOfScheduledNews_IsOnlyForAdmin()
    {
        var (_, admin, user) = await SetupAsync();
        var scheduled = await admin.CreateAsync(Request(publishedAt: DateTime.UtcNow.AddDays(1)),
            TestImages.File(TestImages.Jpeg(), "image/jpeg"));

        await Assert.ThrowsAsync<NotFoundException>(() => user.GetImageAsync(scheduled.Id));
        var image = await admin.GetImageAsync(scheduled.Id);
        Assert.Equal("image/jpeg", image.ContentType);
    }

    [Fact]
    public async Task PublishedNews_DateIsLocked_ButTextAndImageChange()
    {
        var (context, admin, _) = await SetupAsync();
        var created = await admin.CreateAsync(Request(), TestImages.File(TestImages.Png(), "image/png"));

        var locked = await Assert.ThrowsAsync<ValidationException>(() =>
            admin.UpdateAsync(created.Id, Request(publishedAt: DateTime.UtcNow.AddDays(1)), null));
        Assert.Equal(NewsService.PublishedAtLocked, Assert.Single(locked.Errors["publishedAt"]));

        var updated = await admin.UpdateAsync(created.Id, Request("Novi naslov"), null);
        Assert.Equal("Novi naslov", updated.Title);
        Assert.Equal(created.PublishedAt, updated.PublishedAt);

        // Forma vraća i nepromijenjen datum: to nije pokušaj pomjeranja
        var sameDate = await admin.UpdateAsync(created.Id, Request("Treći naslov", created.PublishedAt), null);
        Assert.Equal(("Treći naslov", created.PublishedAt), (sameDate.Title, sameDate.PublishedAt));
        Assert.Equal(TestImages.Png(), (await context.News.AsNoTracking().SingleAsync(n => n.Id == created.Id)).Image);

        await admin.UpdateAsync(created.Id, Request(), TestImages.File(TestImages.WebP(), "image/webp"));
        Assert.Equal("image/webp", (await admin.GetImageAsync(created.Id)).ContentType);
    }

    [Fact]
    public async Task ScheduledNews_CanBeRescheduledOrPublishedNow()
    {
        var (_, admin, _) = await SetupAsync();
        var created = await admin.CreateAsync(Request(publishedAt: DateTime.UtcNow.AddDays(1)),
            TestImages.File(TestImages.Png(), "image/png"));

        var later = DateTime.UtcNow.AddDays(5);
        Assert.Equal(later, (await admin.UpdateAsync(created.Id, Request(publishedAt: later), null)).PublishedAt);
        Assert.True((await admin.UpdateAsync(created.Id, Request(), null)).IsPublished);
    }

    [Fact]
    public async Task MissingNews_IsNotFound()
    {
        var (_, admin, _) = await SetupAsync();

        await Assert.ThrowsAsync<NotFoundException>(() => admin.UpdateAsync(999, Request(), null));
        await Assert.ThrowsAsync<NotFoundException>(() => admin.DeleteAsync(999));
    }
}
