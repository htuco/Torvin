using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Notifikacije o objavi: NotifiedAt se postavlja uslovnim UPDATE-om, koji baza u memoriji nema
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class NewsPublishedSqlServerTests(SqlServerFixture database)
{
    private static string Name(string prefix) => $"{prefix}.{Guid.NewGuid():N}"[..30];

    private sealed record Users(int Active, int Inactive, int Unconfirmed, int Admin);

    private async Task<(Users Users, int NewsId)> SetupAsync(DateTime publishedAt)
    {
        await using var context = database.CreateContext();
        var admin = await TestUsers.AddAsync(context, Name("news.adm"), AppRoles.Admin);
        var active = await TestUsers.AddAsync(context, Name("news.act"), AppRoles.User);
        var inactive = await TestUsers.AddAsync(context, Name("news.ina"), AppRoles.User, isActive: false);
        var unconfirmed = await TestUsers.AddAsync(context, Name("news.unc"), AppRoles.User, emailConfirmed: false);
        var news = new News
        {
            AuthorUserId = admin.Id,
            Title = "Nova funkcija",
            Content = "Tekst",
            Image = TestImages.Png(),
            ImageContentType = "image/png",
            PublishedAt = publishedAt,
        };
        context.News.Add(news);
        await context.SaveChangesAsync();
        return (new Users(active.Id, inactive.Id, unconfirmed.Id, admin.Id), news.Id);
    }

    private async Task HandleAsync(int newsId)
    {
        await using var context = database.CreateContext();
        Assert.True(await NewsHandler(context).HandleAsync(Body(new NewsPublished(Guid.NewGuid(), newsId)), "id", default));
    }

    private async Task<int> CountAsync(int newsId, int userId)
    {
        await using var context = database.CreateContext();
        return await context.Notifications.CountAsync(n => n.RelatedEntityId == newsId && n.UserId == userId
            && n.Type == NotificationType.System);
    }

    [Fact]
    public async Task DueNews_NotifiesOnlyActiveConfirmedUsers_OnceAcrossMessages()
    {
        var (users, newsId) = await SetupAsync(DateTime.UtcNow.AddMinutes(-1));

        await HandleAsync(newsId);
        await HandleAsync(newsId);

        Assert.Equal(1, await CountAsync(newsId, users.Active));
        Assert.Equal(0, await CountAsync(newsId, users.Inactive));
        Assert.Equal(0, await CountAsync(newsId, users.Unconfirmed));
        Assert.Equal(0, await CountAsync(newsId, users.Admin));
        await using var check = database.CreateContext();
        var notification = await check.Notifications.SingleAsync(n => n.RelatedEntityId == newsId && n.UserId == users.Active
            && n.Type == NotificationType.System);
        Assert.Equal(("Nova obavijest", "Nova funkcija"), (notification.Title, notification.Message));
        Assert.NotNull((await check.News.SingleAsync(n => n.Id == newsId)).NotifiedAt);
    }

    [Fact]
    public async Task ScheduledOrDeletedNews_WritesNothing()
    {
        var (scheduledUsers, scheduledId) = await SetupAsync(DateTime.UtcNow.AddDays(1));
        var (deletedUsers, deletedId) = await SetupAsync(DateTime.UtcNow.AddMinutes(-1));
        await using (var context = database.CreateContext())
        {
            context.News.Remove(await context.News.SingleAsync(n => n.Id == deletedId));
            await context.SaveChangesAsync();
        }

        await HandleAsync(scheduledId);
        await HandleAsync(deletedId);

        Assert.Equal(0, await CountAsync(scheduledId, scheduledUsers.Active));
        Assert.Equal(0, await CountAsync(deletedId, deletedUsers.Active));
        await using var check = database.CreateContext();
        Assert.Null((await check.News.SingleAsync(n => n.Id == scheduledId)).NotifiedAt);
    }
}
