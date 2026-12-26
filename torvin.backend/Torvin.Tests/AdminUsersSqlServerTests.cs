using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

// Blokiranje ide kroz uslovni upis (ExecuteUpdate) u transakciji sa karticama i nalozima, a baza u memoriji ga nema,
// pa se blokiranje i aktivacija provjeravaju na pravom SQL Serveru
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class AdminUsersSqlServerTests(SqlServerFixture database)
{
    private const string Reason = "Sumnja na zloupotrebu računa.";

    private sealed class FixedCurrentUser(int userId, string role) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role { get; } = role;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static UserService Service(TorvinDbContext context, int actorId, FakeMessagePublisher? publisher = null,
        IActiveUserCheck? activeUserCheck = null, string role = AppRoles.Admin)
    {
        var currentUser = new FixedCurrentUser(actorId, role);
        publisher ??= new FakeMessagePublisher();
        var audit = new AuditService(context, new HttpContextAccessor());
        return new UserService(context, currentUser,
            new CardService(context, currentUser, new EmailCodeService(context), publisher, audit,
                NullLogger<CardService>.Instance),
            new TransactionService(context, currentUser, publisher, audit, NullLogger<TransactionService>.Instance),
            activeUserCheck ?? new ActiveUserCheck(context, new MemoryCache(new MemoryCacheOptions())),
            publisher, audit, NullLogger<UserService>.Instance);
    }

    private static string Name(string prefix) => $"{prefix}.{Guid.NewGuid():N}"[..30];

    private static async Task<StandingOrder> AddOrderAsync(TorvinDbContext context, Card from, User recipient)
    {
        var order = new StandingOrder
        {
            UserId = from.UserId,
            SourceCardId = from.Id,
            RecipientUserId = recipient.Id,
            Amount = 10m,
            Frequency = StandingOrderFrequency.Monthly,
            StartDate = DateOnly.FromDateTime(DateTime.UtcNow).AddDays(5),
            NextExecutionAt = DateTime.UtcNow.AddDays(5),
            Status = StandingOrderStatus.Active,
        };
        context.StandingOrders.Add(order);
        await context.SaveChangesAsync();
        return order;
    }

    [Fact]
    public async Task Block_BlocksCardsInUse_PausesOrders_AuditsAndSendsOneEmail()
    {
        int adminId, userId, activeId, secondActiveId, pendingId, lostId, orderId, secondOrderId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            var user = await TestUsers.AddAsync(context, Name("blk"), AppRoles.User);
            var recipient = await TestUsers.AddAsync(context, Name("rcp"), AppRoles.User);
            userId = user.Id;
            var active = await TestCards.AddAsync(context, user, 50m, last4: "1111");
            activeId = active.Id;
            pendingId = (await TestCards.AddAsync(context, user, 0m, CardStatusCodes.Pending, last4: "2222")).Id;
            lostId = (await TestCards.AddAsync(context, user, 5m, CardStatusCodes.Lost, last4: "3333")).Id;
            var secondActive = await TestCards.AddAsync(context, user, 20m, currencyCode: CurrencyCodes.EUR, last4: "4444");
            secondActiveId = secondActive.Id;
            orderId = (await AddOrderAsync(context, active, recipient)).Id;
            secondOrderId = (await AddOrderAsync(context, secondActive, recipient)).Id;
        }

        var publisher = new FakeMessagePublisher();
        await using (var context = database.CreateContext())
        {
            var detail = await Service(context, adminId, publisher).BlockAsync(userId, new UserBlockRequest { Reason = Reason });
            Assert.Equal(UserStatus.Blocked, detail.User.Status);
        }

        await using var check = database.CreateContext();
        Assert.False(await check.Users.Where(u => u.Id == userId).Select(u => u.IsActive).SingleAsync());
        var statuses = await check.Cards.Where(c => c.UserId == userId)
            .Select(c => new { c.Id, c.CardStatus.Code })
            .ToDictionaryAsync(c => c.Id, c => c.Code);
        Assert.Equal(CardStatusCodes.Blocked, statuses[activeId]);
        Assert.Equal(CardStatusCodes.Blocked, statuses[secondActiveId]);
        Assert.Equal(CardStatusCodes.Pending, statuses[pendingId]);
        Assert.Equal(CardStatusCodes.Lost, statuses[lostId]);
        Assert.All(await check.StandingOrders.Where(o => o.Id == orderId || o.Id == secondOrderId)
            .Select(o => o.Status).ToListAsync(), status => Assert.Equal(StandingOrderStatus.Paused, status));

        var audit = await check.AuditLogs.Where(a => a.ActorUserId == adminId).Select(a => a.Action).ToListAsync();
        Assert.Contains(AuditActions.UserDeactivated, audit);
        Assert.Contains(AuditActions.CardBlocked, audit);
        Assert.Contains(AuditActions.StandingOrderStatusChanged, audit);
        Assert.Equal(Reason, await check.AuditLogs
            .Where(a => a.Action == AuditActions.UserDeactivated && a.EntityId == userId)
            .Select(a => a.Description).SingleAsync());

        var (queue, message) = Assert.Single(publisher.Published);
        Assert.Equal(QueueNames.Email, queue);
        Assert.Contains(Reason, ((EmailRequested)message).Body);
    }

    [Fact]
    public async Task Block_RejectsAdminsBlankReasonRepeatAndMissingUser()
    {
        int adminId, userId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            userId = (await TestUsers.AddAsync(context, Name("rep"), AppRoles.User)).Id;
        }

        await using var service = database.CreateContext();
        var users = Service(service, adminId);

        var self = await Assert.ThrowsAsync<BusinessException>(
            () => users.BlockAsync(adminId, new UserBlockRequest { Reason = Reason }));
        Assert.Equal(UserService.AdminCannotBeBlocked, self.Message);

        var blank = await Assert.ThrowsAsync<ValidationException>(
            () => users.BlockAsync(userId, new UserBlockRequest { Reason = "      " }));
        Assert.Equal([UserBlockRequest.ReasonLengthMessage], blank.Errors["reason"]);

        await Assert.ThrowsAsync<NotFoundException>(() => users.BlockAsync(int.MaxValue, new UserBlockRequest { Reason = Reason }));

        await users.BlockAsync(userId, new UserBlockRequest { Reason = Reason });
        var again = await Assert.ThrowsAsync<BusinessException>(
            () => users.BlockAsync(userId, new UserBlockRequest { Reason = Reason }));
        Assert.Equal(UserStateMachine.AlreadyBlocked, again.Message);
    }

    [Fact]
    public async Task Activate_RestoresAccount_ButCardsStayBlockedByAdmin()
    {
        int adminId, userId, cardId, blockedByOwnerId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            var user = await TestUsers.AddAsync(context, Name("act"), AppRoles.User);
            userId = user.Id;
            cardId = (await TestCards.AddAsync(context, user, 10m, last4: "4444")).Id;
            // Ovu je korisnik sam blokirao, pa je blokada računa preuzima
            blockedByOwnerId = (await TestCards.AddAsync(context, user, 5m, CardStatusCodes.Blocked, last4: "4445")).Id;
        }

        await using (var context = database.CreateContext())
        {
            var users = Service(context, adminId);
            var notBlocked = await Assert.ThrowsAsync<BusinessException>(() => users.ActivateAsync(userId));
            Assert.Equal(UserStateMachine.NotBlocked, notBlocked.Message);

            await users.BlockAsync(userId, new UserBlockRequest { Reason = Reason });
            var detail = await users.ActivateAsync(userId);
            Assert.Equal(UserStatus.Active, detail.User.Status);
            Assert.Equal(2, detail.Cards.Count);
            Assert.All(detail.Cards, card => Assert.True(card.IsBlockedByAdmin));
        }

        await using var owner = database.CreateContext();
        var cards = new CardService(owner, new FixedCurrentUser(userId, AppRoles.User), new EmailCodeService(owner),
            new FakeMessagePublisher(), new AuditService(owner, new HttpContextAccessor()), NullLogger<CardService>.Instance);
        foreach (var id in new[] { cardId, blockedByOwnerId })
        {
            var exception = await Assert.ThrowsAsync<BusinessException>(() => cards.UnblockAsync(id));
            Assert.Equal(CardService.BlockedByAdmin, exception.Message);
        }

        Assert.Contains(AuditActions.UserActivated, await owner.AuditLogs.Where(a => a.EntityId == userId
            && a.EntityType == nameof(User)).Select(a => a.Action).ToListAsync());
    }

    // Provjera tokena drži "aktivan" u kešu, a blokiranje ga briše, pa sljedeći zahtjev vidi blokadu
    [Fact]
    public async Task BlockAndActivate_ClearTheCachedAnswerOfTokenCheck()
    {
        int adminId, userId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            userId = (await TestUsers.AddAsync(context, Name("tok"), AppRoles.User)).Id;
        }

        var cache = new MemoryCache(new MemoryCacheOptions());
        await using var context2 = database.CreateContext();
        var check = new ActiveUserCheck(context2, cache);
        Assert.True(await check.IsActiveAsync(userId));

        await Service(context2, adminId, activeUserCheck: check).BlockAsync(userId, new UserBlockRequest { Reason = Reason });
        Assert.False(await check.IsActiveAsync(userId));

        await Service(context2, adminId, activeUserCheck: check).ActivateAsync(userId);
        Assert.True(await check.IsActiveAsync(userId));
    }

    [Fact]
    public async Task List_FiltersByStatusAndSearch_AndSkipsAdmins()
    {
        var tag = Guid.NewGuid().ToString("N")[..8];
        int adminId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, $"lst.adm.{tag}", AppRoles.Admin)).Id;
            await TestUsers.AddAsync(context, $"lst.act.{tag}", AppRoles.User);
            await TestUsers.AddAsync(context, $"lst.blk.{tag}", AppRoles.User, isActive: false);
            await TestUsers.AddAsync(context, $"lst.unv.{tag}", AppRoles.User, emailConfirmed: false);
        }

        await using var check = database.CreateContext();
        var users = Service(check, adminId);

        var all = await users.GetAllAsync(new UserSearchObject { Fts = tag });
        Assert.Equal(3, all.TotalCount);
        Assert.DoesNotContain(all.Items, u => u.Id == adminId);

        var blocked = Assert.Single((await users.GetAllAsync(new UserSearchObject { Fts = tag, Status = UserStatus.Blocked })).Items);
        Assert.Equal($"lst.blk.{tag}", blocked.Username);
        var unverified = Assert.Single((await users.GetAllAsync(
            new UserSearchObject { Fts = tag, Status = UserStatus.Unverified })).Items);
        Assert.Equal($"lst.unv.{tag}", unverified.Username);
        var active = Assert.Single((await users.GetAllAsync(new UserSearchObject { Fts = tag, Status = UserStatus.Active })).Items);
        Assert.Equal($"lst.act.{tag}", active.Username);
    }

    [Fact]
    public async Task Detail_HasBalancesPerCurrencyCardsAndRecentTransactions()
    {
        int adminId, userId;
        await using (var context = database.CreateContext())
        {
            adminId = (await TestUsers.AddAsync(context, Name("adm"), AppRoles.Admin)).Id;
            var user = await TestUsers.AddAsync(context, Name("det"), AppRoles.User);
            var other = await TestUsers.AddAsync(context, Name("oth"), AppRoles.User);
            userId = user.Id;
            var bam = await TestCards.AddAsync(context, user, 10m, last4: "5551");
            await TestCards.AddAsync(context, user, 2.5m, CardStatusCodes.Blocked, last4: "5552");
            await TestCards.AddAsync(context, user, 7m, currencyCode: CurrencyCodes.EUR, last4: "5553");
            var otherCard = await TestCards.AddAsync(context, other, 0m, last4: "5554");
            for (var i = 0; i < UserService.RecentTransactionCount + 1; i++)
            {
                await TestTransactions.AddAsync(context, i % 2 == 0 ? bam : otherCard, i % 2 == 0 ? otherCard : bam, 1m);
            }
        }

        await using var check = database.CreateContext();
        var detail = await Service(check, adminId).GetByIdAsync(userId);

        Assert.Equal([(CurrencyCodes.BAM, 12.5m), (CurrencyCodes.EUR, 7m)], detail.Balances.Select(b => (b.CurrencyCode, b.Total)));
        Assert.Equal(3, detail.Cards.Count);
        Assert.Equal(3, detail.User.CardCount);
        Assert.Equal(UserService.RecentTransactionCount, detail.RecentTransactions.Count);
        Assert.All(detail.RecentTransactions, t => Assert.True(t.SenderUserId == userId || t.ReceiverUserId == userId));
        await Assert.ThrowsAsync<NotFoundException>(() => Service(check, adminId).GetByIdAsync(adminId));
    }
}
