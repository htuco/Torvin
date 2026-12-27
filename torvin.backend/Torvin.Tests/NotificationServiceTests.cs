using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Liste, broj nepročitanih, tuđa i već pročitana notifikacija nad bazom u memoriji. Upis pročitanog ide kroz
// ExecuteUpdate, koji baza u memoriji ne podržava, pa je u NotificationReadSqlServerTests
public class NotificationServiceTests
{
    private sealed class TestCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static async Task<(TorvinDbContext Context, User Me, User Other)> NewDatabaseAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var me = await TestUsers.AddAsync(context, "ja", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "drugi", AppRoles.User);
        return (context, me, other);
    }

    private static NotificationService Service(TorvinDbContext context, User user) =>
        new(context, new TestCurrentUser(user.Id));

    private static async Task<Notification> AddAsync(TorvinDbContext context, User user, bool isRead = false,
        DateTime? createdAt = null, DateTime? readAt = null)
    {
        var notification = new Notification
        {
            UserId = user.Id,
            Type = NotificationType.TransactionReceived,
            Title = "Primljen novac",
            Message = "Tekst",
            IsRead = isRead,
            ReadAt = readAt,
            RelatedEntityId = 7,

            // Interceptor postavlja CreatedAt samo kad nije zadan
            CreatedAt = createdAt ?? default,
        };
        context.Notifications.Add(notification);
        await context.SaveChangesAsync();
        context.ChangeTracker.Clear();
        return notification;
    }

    [Fact]
    public async Task GetMine_ReturnsOnlyMine_NewestFirst()
    {
        var (context, me, other) = await NewDatabaseAsync();
        var older = await AddAsync(context, me, createdAt: DateTime.UtcNow.AddHours(-2));
        var newer = await AddAsync(context, me, isRead: true, createdAt: DateTime.UtcNow.AddHours(-1));
        await AddAsync(context, other);

        var page = await Service(context, me).GetMineAsync(new NotificationSearchObject());

        Assert.Equal(2, page.TotalCount);
        Assert.Equal([newer.Id, older.Id], page.Items.Select(n => n.Id));
        Assert.Equal(7, page.Items[0].RelatedEntityId);
    }

    [Fact]
    public async Task GetMine_Fts_SearchesTitleAndMessage_WithinUnread()
    {
        var (context, me, other) = await NewDatabaseAsync();
        var unread = await AddAsync(context, me);
        await AddAsync(context, me, isRead: true);
        await AddAsync(context, other);
        var service = Service(context, me);

        Assert.Equal(2, (await service.GetMineAsync(new NotificationSearchObject { Fts = " novac " })).TotalCount);
        Assert.Equal(2, (await service.GetMineAsync(new NotificationSearchObject { Fts = "Tekst" })).TotalCount);
        Assert.Equal(0, (await service.GetMineAsync(new NotificationSearchObject { Fts = "kartica" })).TotalCount);
        var both = await service.GetMineAsync(new NotificationSearchObject { Fts = "novac", UnreadOnly = true });
        Assert.Equal(unread.Id, Assert.Single(both.Items).Id);
    }

    [Fact]
    public async Task GetMine_UnreadOnly_SkipsRead()
    {
        var (context, me, _) = await NewDatabaseAsync();
        var unread = await AddAsync(context, me);
        await AddAsync(context, me, isRead: true);

        var page = await Service(context, me).GetMineAsync(new NotificationSearchObject { UnreadOnly = true });

        Assert.Equal([unread.Id], page.Items.Select(n => n.Id));
    }

    [Fact]
    public async Task GetUnreadCount_CountsOnlyMyUnread()
    {
        var (context, me, other) = await NewDatabaseAsync();
        await AddAsync(context, me);
        await AddAsync(context, me);
        await AddAsync(context, me, isRead: true);
        await AddAsync(context, other);

        var count = await Service(context, me).GetUnreadCountAsync();

        Assert.Equal(2, count.Count);
    }

    [Fact]
    public async Task MarkRead_AlreadyRead_KeepsFirstReadAt()
    {
        var (context, me, _) = await NewDatabaseAsync();
        var firstRead = DateTime.UtcNow.AddDays(-1);
        var notification = await AddAsync(context, me, isRead: true, readAt: firstRead);

        var response = await Service(context, me).MarkReadAsync(notification.Id);

        Assert.Equal(firstRead, response.ReadAt);
    }

    [Fact]
    public async Task MarkRead_OthersOrMissing_IsNotFound_AndOthersStaysUnread()
    {
        var (context, me, other) = await NewDatabaseAsync();
        var others = await AddAsync(context, other);

        var exception = await Assert.ThrowsAsync<NotFoundException>(() => Service(context, me).MarkReadAsync(others.Id));
        Assert.Equal(NotificationService.NotFound, exception.Message);
        await Assert.ThrowsAsync<NotFoundException>(() => Service(context, me).MarkReadAsync(999_999));

        Assert.False((await context.Notifications.AsNoTracking().SingleAsync(n => n.Id == others.Id)).IsRead);
    }
}
