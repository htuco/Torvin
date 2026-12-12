using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Označavanje pročitanim je UPDATE kroz ExecuteUpdate, koji baza u memoriji ne podržava, pa se provjerava na pravom
// SQL Serveru: dira samo moje nepročitane, a tuđe i već pročitane ostavlja kakve jesu
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class NotificationReadSqlServerTests(SqlServerFixture database)
{
    private sealed class TestCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static Notification New(int userId, bool isRead = false, DateTime? readAt = null) => new()
    {
        UserId = userId,
        Type = NotificationType.TransactionReceived,
        Title = "Primljen novac",
        Message = "Tekst",
        IsRead = isRead,
        ReadAt = readAt,
    };

    [Fact]
    public async Task MarkRead_SetsReadAt_OnlyOnThatNotification()
    {
        int meId, targetId, otherId;
        await using (var setup = database.CreateContext())
        {
            meId = (await TestUsers.AddAsync(setup, $"nr.{Guid.NewGuid():N}"[..30], AppRoles.User)).Id;
            var target = New(meId);
            var other = New(meId);
            setup.Notifications.AddRange(target, other);
            await setup.SaveChangesAsync();
            targetId = target.Id;
            otherId = other.Id;
        }

        var before = DateTime.UtcNow.AddSeconds(-1);
        await using (var context = database.CreateContext())
        {
            var response = await new NotificationService(context, new TestCurrentUser(meId)).MarkReadAsync(targetId);
            Assert.True(response.IsRead);
            Assert.True(response.ReadAt >= before);
        }

        await using var check = database.CreateContext();
        var targetNow = await check.Notifications.AsNoTracking().SingleAsync(n => n.Id == targetId);
        Assert.Equal(targetNow.ReadAt, targetNow.ModifiedAt);
        Assert.False((await check.Notifications.AsNoTracking().SingleAsync(n => n.Id == otherId)).IsRead);
    }

    // Dva prva čitanja u isto vrijeme: obje provjere vide nepročitanu, ali uslov u UPDATE-u pusti samo prvi upis
    [Fact]
    public async Task ConcurrentMarkRead_KeepsFirstReadAt()
    {
        int meId, notificationId;
        await using (var setup = database.CreateContext())
        {
            meId = (await TestUsers.AddAsync(setup, $"nr.{Guid.NewGuid():N}"[..30], AppRoles.User)).Id;
            var notification = New(meId);
            setup.Notifications.Add(notification);
            await setup.SaveChangesAsync();
            notificationId = notification.Id;
        }

        await using var first = database.CreateContext();
        await using var second = database.CreateContext();
        var responses = await Task.WhenAll(
            new NotificationService(first, new TestCurrentUser(meId)).MarkReadAsync(notificationId),
            new NotificationService(second, new TestCurrentUser(meId)).MarkReadAsync(notificationId));

        await using var check = database.CreateContext();
        var stored = await check.Notifications.AsNoTracking().SingleAsync(n => n.Id == notificationId);
        Assert.All(responses, response => Assert.Equal(stored.ReadAt, response.ReadAt));
    }

    [Fact]
    public async Task MarkAllRead_TouchesOnlyMyUnread()
    {
        var firstRead = new DateTime(2026, 1, 1, 12, 0, 0, DateTimeKind.Utc);
        int meId, otherId, alreadyReadId;
        DateTime createdModifiedAt;
        await using (var setup = database.CreateContext())
        {
            meId = (await TestUsers.AddAsync(setup, $"nr.{Guid.NewGuid():N}"[..30], AppRoles.User)).Id;
            otherId = (await TestUsers.AddAsync(setup, $"nr.{Guid.NewGuid():N}"[..30], AppRoles.User)).Id;
            var alreadyRead = New(meId, isRead: true, readAt: firstRead);
            setup.Notifications.AddRange(New(meId), New(meId), alreadyRead, New(otherId));
            await setup.SaveChangesAsync();
            alreadyReadId = alreadyRead.Id;
            createdModifiedAt = alreadyRead.ModifiedAt;
        }

        var before = DateTime.UtcNow;
        await using (var context = database.CreateContext())
        {
            var marked = await new NotificationService(context, new TestCurrentUser(meId)).MarkAllReadAsync();
            Assert.Equal(2, marked);
        }

        await using var check = database.CreateContext();
        var mine = await check.Notifications.AsNoTracking().Where(n => n.UserId == meId).ToListAsync();
        Assert.All(mine, n => Assert.True(n.IsRead));
        Assert.All(mine.Where(n => n.Id != alreadyReadId), n =>
        {
            Assert.True(n.ReadAt >= before.AddSeconds(-1));
            Assert.Equal(n.ReadAt, n.ModifiedAt);
        });

        var alreadyReadNow = mine.Single(n => n.Id == alreadyReadId);
        Assert.Equal(firstRead, alreadyReadNow.ReadAt);
        Assert.Equal(createdModifiedAt, alreadyReadNow.ModifiedAt);

        var others = await check.Notifications.AsNoTracking().SingleAsync(n => n.UserId == otherId);
        Assert.False(others.IsRead);
        Assert.Null(others.ReadAt);
    }
}
