extern alias worker;

using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Torvin.Model.Messages;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using worker::Torvin.Worker.NewsScheduling;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Zakazivač obavijesti samo objavljuje dospjele objave bez poslane notifikacije. Upis notifikacija (uslovni UPDATE)
// se testira nad SQL Serverom u NewsPublishedSqlServerTests
public class NewsWorkerTests
{
    private static News News(DateTime publishedAt, DateTime? notifiedAt = null) => new()
    {
        AuthorUserId = 1,
        Title = "Obavijest",
        Content = "Tekst",
        Image = TestImages.Png(),
        ImageContentType = "image/png",
        PublishedAt = publishedAt,
        NotifiedAt = notifiedAt,
    };

    [Fact]
    public async Task PublishesOnlyDueNewsWithoutNotification()
    {
        var options = TestDatabase.CreateOptions();
        News due;
        await using (var context = new TorvinDbContext(options))
        {
            due = News(DateTime.UtcNow.AddMinutes(-5));
            var deleted = News(DateTime.UtcNow.AddMinutes(-5));
            context.News.AddRange(due, deleted, News(DateTime.UtcNow.AddDays(1)),
                News(DateTime.UtcNow.AddDays(-3), notifiedAt: DateTime.UtcNow.AddDays(-3)));
            await context.SaveChangesAsync();
            context.News.Remove(deleted);
            await context.SaveChangesAsync();
        }

        var services = new ServiceCollection();
        services.AddScoped(_ => new TorvinDbContext(options));
        await using var provider = services.BuildServiceProvider();
        var publisher = new FakeMessagePublisher();
        var scheduler = new NewsScheduler(provider.GetRequiredService<IServiceScopeFactory>(), publisher,
            Options.Create(new NewsSchedulerOptions { IntervalSeconds = 60 }), NullLogger<NewsScheduler>.Instance);

        await scheduler.PublishDueAsync(default);

        var (queue, message) = Assert.Single(publisher.Published);
        Assert.Equal(QueueNames.NewsPublished, queue);
        Assert.Equal(due.Id, ((NewsPublished)message).NewsId);
    }

    [Fact]
    public async Task InvalidMessage_GoesToDeadLetter()
    {
        var context = await NewContextAsync();

        Assert.False(await NewsHandler(context).HandleAsync(Invalid(), "id", default));
    }
}
