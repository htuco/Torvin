extern alias worker;

using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StandingOrders;
using Torvin.Services.StateMachines;
using worker::Torvin.Worker.Cards;
using worker::Torvin.Worker.Consumers;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Istek kartice: zakazivač nađe istekle, a consumer im mijenja status kroz CardService. Dan je lokalni (Europe/Sarajevo)
public class CardExpiryTests
{
    private static DateOnly Today => NextRunCalculator.LocalDate(DateTime.UtcNow);

    // Worker nema prijavljenog korisnika. Čitanje korisnika bi u njemu palo, pa pada i ovdje
    private sealed class NoUser : ICurrentUserService
    {
        public int UserId => throw new InvalidOperationException("U Workeru nema prijavljenog korisnika.");
        public string Role => throw new InvalidOperationException();
        public string TokenId => throw new InvalidOperationException();
        public DateTime TokenExpiresAt => throw new InvalidOperationException();
    }

    private sealed class SignedIn(int userId, string role = AppRoles.User) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role { get; } = role;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static CardService Cards(TorvinDbContext context, ICurrentUserService user, FakeMessagePublisher? publisher = null) =>
        new(context, user, new EmailCodeService(context), publisher ?? new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<CardService>.Instance);

    private static CardExpiryDueHandler Handler(TorvinDbContext context) =>
        new(context, Cards(context, new NoUser()), Retry(), NullLogger<CardExpiryDueHandler>.Instance);

    private static async Task<Card> AddCardAsync(TorvinDbContext context, User owner, DateOnly expiresAt,
        string statusCode = CardStatusCodes.Active, decimal balance = 80m, string last4 = "7301")
    {
        var card = await TestCards.AddAsync(context, owner, balance, statusCode, isDefault: true, last4: last4);
        card.ExpiresAt = expiresAt;
        await context.SaveChangesAsync();
        return card;
    }

    private static async Task<string> StatusAsync(TorvinDbContext context, Card card) =>
        await context.Cards.AsNoTracking().Where(c => c.Id == card.Id).Select(c => c.CardStatus.Code).SingleAsync();

    [Fact]
    public async Task DayAfterExpiry_CardExpires_OrdersPause_AndOwnerIsNotifiedOnce()
    {
        var context = await NewContextAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var recipient = await TestUsers.AddAsync(context, "primalac", AppRoles.User);
        var card = await AddCardAsync(context, owner, Today.AddDays(-1));
        var order = new StandingOrder
        {
            UserId = owner.Id, SourceCardId = card.Id, RecipientUserId = recipient.Id, Amount = 10m,
            Frequency = StandingOrderFrequency.Monthly, StartDate = Today, NextExecutionAt = DateTime.UtcNow.AddDays(3),
        };
        context.StandingOrders.Add(order);
        await context.SaveChangesAsync();
        var handler = Handler(context);

        // Zakazivač poslije ponovnog pokretanja objavi novu poruku za istu karticu
        var message = new CardExpiryDue(Guid.NewGuid(), card.Id);
        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        Assert.True(await handler.HandleAsync(Body(new CardExpiryDue(Guid.NewGuid(), card.Id)), "id", default));

        var saved = await context.Cards.AsNoTracking().Include(c => c.CardStatus).SingleAsync();
        Assert.Equal((CardStatusCodes.Expired, 80m, true), (saved.CardStatus.Code, saved.Balance, saved.IsDefault));
        var paused = await context.StandingOrders.AsNoTracking().SingleAsync();
        Assert.Equal((StandingOrderStatus.Paused, null), (paused.Status, paused.NextExecutionAt));
        Assert.All(await context.AuditLogs.AsNoTracking().ToListAsync(), audit => Assert.Null(audit.ActorUserId));
        var notification = await context.Notifications.AsNoTracking().SingleAsync();
        Assert.Equal((owner.Id, NotificationType.CardStatusChanged, card.Id),
            (notification.UserId, notification.Type, notification.RelatedEntityId));
        Assert.Equal("Kartica •••• 7301 je istekla i više se ne može koristiti. Trajni nalozi s ove kartice su pauzirani. Balans od 80,00 BAM možete prebaciti na svoju drugu aktivnu karticu.",
            notification.Message);
    }

    [Fact]
    public async Task LastDay_CardStillWorks()
    {
        var context = await NewContextAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var card = await AddCardAsync(context, owner, Today);

        Assert.True(await Handler(context).HandleAsync(Body(new CardExpiryDue(Guid.NewGuid(), card.Id)), "id", default));

        Assert.Equal(CardStatusCodes.Active, await StatusAsync(context, card));
        Assert.False(await context.Notifications.AnyAsync());
    }

    [Theory]
    [InlineData(CardStatusCodes.Pending, CardStatusCodes.Expired)]
    [InlineData(CardStatusCodes.Blocked, CardStatusCodes.Expired)]
    [InlineData(CardStatusCodes.Lost, CardStatusCodes.Lost)]
    [InlineData(CardStatusCodes.Stolen, CardStatusCodes.Stolen)]
    [InlineData(CardStatusCodes.Closed, CardStatusCodes.Closed)]
    public async Task OtherStatuses_ExpireOnlyWhenCardCouldBeUsedAgain(string from, string to)
    {
        var context = await NewContextAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var card = await AddCardAsync(context, owner, Today.AddDays(-1), from, balance: 0m);

        await Handler(context).HandleAsync(Body(new CardExpiryDue(Guid.NewGuid(), card.Id)), "id", default);

        Assert.Equal(to, await StatusAsync(context, card));
        Assert.Equal(to == CardStatusCodes.Expired ? 1 : 0, await context.Notifications.CountAsync());
    }

    // S istekle kartice vlasnik prebacuje balans, pa bi istek zaobišao blokadu administratora
    [Fact]
    public async Task CardBlockedByAdmin_ExpiresOnlyAfterAdminUnblocksIt()
    {
        var context = await NewContextAsync();
        var admin = await TestUsers.AddAsync(context, "admin.istek", AppRoles.Admin);
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var card = await AddCardAsync(context, owner, Today.AddDays(-1));
        var publisher = new FakeMessagePublisher();
        var asAdmin = Cards(context, new SignedIn(admin.Id, AppRoles.Admin), publisher);
        async Task<CardStatusChangeRequest> To(string code) => new()
        {
            CardStatusId = await context.CardStatuses.Where(s => s.Code == code).Select(s => s.Id).SingleAsync(),
            Reason = "Provjera sumnjivih uplata.",
        };

        await asAdmin.ChangeStatusAsync(card.Id, await To(CardStatusCodes.Blocked));
        await Handler(context).HandleAsync(Body(new CardExpiryDue(Guid.NewGuid(), card.Id)), "id", default);
        Assert.Equal(CardStatusCodes.Blocked, await StatusAsync(context, card));

        await asAdmin.ChangeStatusAsync(card.Id, await To(CardStatusCodes.Active));
        var due = Assert.IsType<CardExpiryDue>(publisher.Published[^1].Message);
        await Handler(context).HandleAsync(Body(due), "id", default);
        Assert.Equal(CardStatusCodes.Expired, await StatusAsync(context, card));
    }

    [Fact]
    public async Task ExpiredCard_CannotSend_ButWholeBalanceMovesToAnotherCard()
    {
        var context = await NewContextAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var expired = await AddCardAsync(context, owner, Today.AddDays(-1), CardStatusCodes.Expired);
        var active = await TestCards.AddAsync(context, owner, 5m, last4: "7302");
        var service = new TransactionService(context, new SignedIn(owner.Id), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

        var send = await Assert.ThrowsAsync<ValidationException>(() => service.CreateAsync(
            new TransactionInsertRequest { FromCardId = expired.Id, ToUserId = owner.Id, Amount = 10m }));
        Assert.Equal([TransactionService.CardNotActive("7301")], send.Errors["fromCardId"]);

        await service.MoveBalanceAsync(expired.Id, new CardBalanceMoveRequest { ToCardId = active.Id });
        Assert.Equal([0m, 85m], await context.Cards.AsNoTracking().OrderBy(c => c.Id).Select(c => c.Balance).ToListAsync());
    }

    [Fact]
    public void ExpiredStatus_IsSetOnlyBySystem_AndOnlyAdminCloses()
    {
        foreach (var from in CardStatusCodes.All)
        {
            Assert.False(CardStateMachine.CanChange(from, CardStatusCodes.Expired, CardActor.Owner));
            Assert.False(CardStateMachine.CanChange(from, CardStatusCodes.Expired, CardActor.Admin));
        }

        Assert.True(CardStateMachine.CanChange(CardStatusCodes.Expired, CardStatusCodes.Closed, CardActor.Admin));
        Assert.False(CardStateMachine.CanChange(CardStatusCodes.Expired, CardStatusCodes.Closed, CardActor.Owner));
        var exception = Assert.Throws<BusinessException>(
            () => CardStateMachine.EnsureCanChange(CardStatusCodes.Expired, CardStatusCodes.Active, CardActor.Admin));
        Assert.Equal(CardStateMachine.ExpiredCannotBeUsed, exception.Message);
    }

    [Fact]
    public async Task Scheduler_PublishesOnlyCardsPastTheirLastDay()
    {
        var options = TestDatabase.CreateOptions();
        Card expired, blocked;
        await using (var context = new TorvinDbContext(options))
        {
            await context.Database.EnsureCreatedAsync();
            var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
            expired = await AddCardAsync(context, owner, Today.AddDays(-1));
            blocked = await AddCardAsync(context, owner, Today.AddDays(-40), CardStatusCodes.Blocked);
            await AddCardAsync(context, owner, Today);
            await AddCardAsync(context, owner, Today.AddDays(-1), CardStatusCodes.Expired);
            await AddCardAsync(context, owner, Today.AddDays(-1), CardStatusCodes.Lost);
        }

        var services = new ServiceCollection();
        services.AddScoped(_ => new TorvinDbContext(options));
        await using var provider = services.BuildServiceProvider();
        var publisher = new FakeMessagePublisher();
        var scheduler = new CardExpiryScheduler(provider.GetRequiredService<IServiceScopeFactory>(), publisher,
            NullLogger<CardExpiryScheduler>.Instance);

        await scheduler.PublishDueAsync(default);

        Assert.All(publisher.Published, p => Assert.Equal(QueueNames.CardExpiryDue, p.Queue));
        Assert.Equal([expired.Id, blocked.Id], publisher.Published.Select(p => ((CardExpiryDue)p.Message).CardId));
    }

    // Uvijek 00:05 sljedećeg sarajevskog dana: zimi UTC+1, ljeti UTC+2, i preko dana kad se sat pomjera
    [Theory]
    [InlineData("2026-12-25T12:00:00Z", "2026-12-25T23:05:00Z")]
    [InlineData("2026-12-25T23:05:00Z", "2026-12-26T23:05:00Z")]
    [InlineData("2026-07-01T12:00:00Z", "2026-07-01T22:05:00Z")]
    [InlineData("2026-03-28T23:05:00Z", "2026-03-29T22:05:00Z")]
    [InlineData("2026-10-24T22:05:00Z", "2026-10-25T23:05:00Z")]
    public void NextRun_IsFiveMinutesPastLocalMidnight(string now, string expected)
    {
        static DateTime Utc(string value) => DateTimeOffset.Parse(value, System.Globalization.CultureInfo.InvariantCulture).UtcDateTime;

        Assert.Equal(Utc(expected), CardExpiryScheduler.NextRunUtc(Utc(now)));
    }

    [Fact]
    public async Task InvalidMessage_GoesToDeadLetter()
    {
        var context = await NewContextAsync();

        Assert.False(await Handler(context).HandleAsync(Invalid(), "id", default));
    }
}
