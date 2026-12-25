using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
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

namespace Torvin.Tests;

// Izvršenje trajnog naloga nad pravim SQL Serverom: preuzimanje naloga je uslovni UPDATE, koji baza u memoriji nema.
// Servis se pravi kao u Workeru, bez prijavljenog korisnika, pa test dokazuje i da ga izvršenje ne čita
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class StandingOrderExecutionSqlServerTests(SqlServerFixture database)
{
    private static readonly DateOnly Today = NextRunCalculator.LocalDate(DateTime.UtcNow);

    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static TransactionService Service(TorvinDbContext context, FakeMessagePublisher? publisher = null) =>
        new(context, new CurrentUserService(new HttpContextAccessor()), publisher ?? new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

    private static DateTime Run(DateOnly date) => NextRunCalculator.ToRunUtc(date);

    private static StandingOrderDue Due(StandingOrder order) => new(Guid.NewGuid(), order.Id, order.NextExecutionAt!.Value);

    private async Task<(User Owner, Card From, User Recipient, Card To)> PartiesAsync(decimal balance)
    {
        await using var context = database.CreateContext();
        var owner = await TestUsers.AddAsync(context, $"so.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var from = await TestCards.AddAsync(context, owner, balance, isDefault: true, last4: "1111");
        var recipient = await TestUsers.AddAsync(context, $"so.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var to = await TestCards.AddAsync(context, recipient, 0m, isDefault: true, last4: "2222");
        return (owner, from, recipient, to);
    }

    // Nalog s dospjelim terminom (prošli dan u 08:00), pa je izvršiv u bilo koje doba dana
    private async Task<StandingOrder> OrderAsync(User owner, Card from, User recipient, decimal amount,
        StandingOrderFrequency frequency, DateOnly start, DateOnly? end = null,
        StandingOrderStatus status = StandingOrderStatus.Active)
    {
        await using var context = database.CreateContext();
        var order = new StandingOrder
        {
            UserId = owner.Id,
            SourceCardId = from.Id,
            RecipientUserId = recipient.Id,
            Amount = amount,
            Frequency = frequency,
            StartDate = start,
            EndDate = end,
            NextExecutionAt = Run(start),
            Status = status,
        };
        context.StandingOrders.Add(order);
        await context.SaveChangesAsync();
        return order;
    }

    private async Task<StandingOrderExecutionStatus?> ExecuteAsync(StandingOrderDue message,
        FakeMessagePublisher? publisher = null)
    {
        await using var context = database.CreateContext();
        return await Service(context, publisher).ExecuteStandingOrderAsync(message);
    }

    private async Task<StandingOrder> ReloadAsync(StandingOrder order)
    {
        await using var context = database.CreateContext();
        return await context.StandingOrders.AsNoTracking().Include(o => o.Executions).SingleAsync(o => o.Id == order.Id);
    }

    private async Task<decimal> BalanceAsync(Card card)
    {
        await using var context = database.CreateContext();
        return await context.Cards.Where(c => c.Id == card.Id).Select(c => c.Balance).SingleAsync();
    }

    // Simulira prolazak sata do ponovnog pokušaja: termin pokušaja se vrati u prošlost
    private async Task<StandingOrderDue> MakeDueAgainAsync(StandingOrder order)
    {
        await using var context = database.CreateContext();
        var tracked = await context.StandingOrders.SingleAsync(o => o.Id == order.Id);
        tracked.NextExecutionAt = DateTime.UtcNow.AddMinutes(-1);
        await context.SaveChangesAsync();
        return Due(tracked);
    }

    [Fact]
    public async Task DueOrder_IsExecutedOnce_WithTransactionNotificationAndEvent()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));
        var message = Due(order);
        var publisher = new FakeMessagePublisher();

        var first = await ExecuteAsync(message, publisher);
        var second = await ExecuteAsync(message, publisher);

        Assert.Equal(StandingOrderExecutionStatus.Succeeded, first);
        Assert.Null(second);
        Assert.Equal(70m, await BalanceAsync(from));
        Assert.Equal(30m, await BalanceAsync(to));

        var saved = await ReloadAsync(order);
        Assert.Equal(StandingOrderStatus.Active, saved.Status);
        Assert.Equal(Run(Today.AddDays(1)), saved.NextExecutionAt);
        var execution = Assert.Single(saved.Executions);
        Assert.Equal((StandingOrderExecutionStatus.Succeeded, 1, message.DueAt),
            (execution.Status, execution.AttemptNumber, execution.ScheduledFor));

        await using var check = database.CreateContext();
        var transaction = await check.Transactions.Include(t => t.TransactionType)
            .SingleAsync(t => t.Id == execution.TransactionId);
        Assert.Equal(TransactionTypeCodes.StandingOrder, transaction.TransactionType.Code);
        Assert.True(await check.AuditLogs.AnyAsync(a => a.Action == AuditActions.TransactionCompleted
            && a.Description!.StartsWith("Trajni nalog: 30.00")
            && a.EntityId == transaction.Id && a.ActorUserId == owner.Id));
        var notification = await check.Notifications.SingleAsync(n => n.UserId == owner.Id);
        Assert.Equal((NotificationType.StandingOrderExecuted, "Trajni nalog izvršen", message.MessageId),
            (notification.Type, notification.Title, notification.SourceMessageId));
        var completed = Assert.Single(publisher.Published.Select(p => p.Message).OfType<TransactionCompleted>());
        Assert.Equal(transaction.Id, completed.TransactionId);
    }

    // Dva Workera (ili ista poruka dvaput) u isto vrijeme: drugi čeka zaključan red i onda ne nađe nalog s tim terminom
    [Fact]
    public async Task TwoConcurrentExecutions_OfSameTerm_PayOnce()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));
        var message = Due(order);

        var results = await Task.WhenAll(ExecuteAsync(message), ExecuteAsync(message with { MessageId = Guid.NewGuid() }));

        Assert.Single(results, r => r == StandingOrderExecutionStatus.Succeeded);
        Assert.Single(results, r => r is null);
        Assert.Equal(70m, await BalanceAsync(from));
        Assert.Equal(30m, await BalanceAsync(to));
        Assert.Single((await ReloadAsync(order)).Executions);
    }

    [Fact]
    public async Task InsufficientFunds_RecordsFailedAttempt_WithoutMovingMoney()
    {
        var (owner, from, recipient, to) = await PartiesAsync(10m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Monthly, Today.AddDays(-1));
        var publisher = new FakeMessagePublisher();
        var before = DateTime.UtcNow;

        var result = await ExecuteAsync(Due(order), publisher);

        Assert.Equal(StandingOrderExecutionStatus.Failed, result);
        Assert.Equal(10m, await BalanceAsync(from));
        Assert.Equal(0m, await BalanceAsync(to));
        Assert.Empty(publisher.Published);

        var saved = await ReloadAsync(order);
        Assert.Equal(StandingOrderStatus.Active, saved.Status);
        Assert.InRange(saved.NextExecutionAt!.Value, before + StandingOrderStateMachine.RetryDelay,
            DateTime.UtcNow + StandingOrderStateMachine.RetryDelay);
        var execution = Assert.Single(saved.Executions);
        Assert.Equal((StandingOrderExecutionStatus.Failed, 1, TransactionService.InsufficientFunds("1111"), (int?)null),
            (execution.Status, execution.AttemptNumber, execution.FailureReason, execution.TransactionId));

        await using var check = database.CreateContext();
        var notification = await check.Notifications.SingleAsync(n => n.UserId == owner.Id);
        Assert.Equal("Trajni nalog nije izvršen", notification.Title);
        Assert.Contains(TransactionService.InsufficientFunds("1111"), notification.Message);
    }

    [Fact]
    public async Task ThirdFailedAttempt_OfSameTerm_FailsTheOrder()
    {
        var (owner, from, recipient, _) = await PartiesAsync(0m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Monthly, Today.AddDays(-1));

        await ExecuteAsync(Due(order));
        await ExecuteAsync(await MakeDueAgainAsync(order));
        var third = await ExecuteAsync(await MakeDueAgainAsync(order));

        Assert.Equal(StandingOrderExecutionStatus.Failed, third);
        var saved = await ReloadAsync(order);
        Assert.Equal(StandingOrderStatus.Failed, saved.Status);
        Assert.Null(saved.NextExecutionAt);
        Assert.Equal([1, 2, 3], saved.Executions.OrderBy(e => e.Id).Select(e => e.AttemptNumber));
        Assert.All(saved.Executions, e => Assert.Equal(Run(Today.AddDays(-1)), e.ScheduledFor));

        await using var check = database.CreateContext();
        Assert.True(await check.AuditLogs.AnyAsync(a => a.Action == AuditActions.StandingOrderStatusChanged
            && a.EntityId == order.Id && a.ActorUserId == null));
        Assert.True(await check.Notifications.AnyAsync(n => n.UserId == owner.Id && n.Title == "Trajni nalog zaustavljen"));
    }

    // Worker je bio ugašen tri dana: zakašnjeli termin dobija svoja tri pokušaja, sva s istim (starim) terminom
    [Fact]
    public async Task LateTerm_GetsThreeAttempts_ThenOrderFails()
    {
        var (owner, from, recipient, _) = await PartiesAsync(0m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-3));

        await ExecuteAsync(Due(order));
        await ExecuteAsync(await MakeDueAgainAsync(order));
        await ExecuteAsync(await MakeDueAgainAsync(order));

        var saved = await ReloadAsync(order);
        Assert.Equal(StandingOrderStatus.Failed, saved.Status);
        Assert.Equal([(Run(Today.AddDays(-3)), 1), (Run(Today.AddDays(-3)), 2), (Run(Today.AddDays(-3)), 3)],
            saved.Executions.OrderBy(e => e.Id).Select(e => (e.ScheduledFor, e.AttemptNumber)));
    }

    // Neuspio termin se ne ponavlja kad dođe sljedeći termin niza (npr. nalog je pokušan prekjuče, a nastavljen danas)
    [Fact]
    public async Task NextTermAfterFailedTerm_StartsWithFirstAttempt()
    {
        var (owner, from, recipient, _) = await PartiesAsync(100m);
        var order = await OrderAsync(owner, from, recipient, 300m, StandingOrderFrequency.Daily, Today.AddDays(-2));
        await ExecuteAsync(Due(order));

        // Pokušaj je bio na dan termina, a sljedeći termin niza je jučerašnji
        await using (var context = database.CreateContext())
        {
            await context.StandingOrderExecutions.Where(e => e.StandingOrderId == order.Id)
                .ExecuteUpdateAsync(setters => setters.SetProperty(e => e.CreatedAt, Run(Today.AddDays(-2)).AddMinutes(1)));
            var tracked = await context.StandingOrders.SingleAsync(o => o.Id == order.Id);
            tracked.NextExecutionAt = Run(Today.AddDays(-1));
            await context.SaveChangesAsync();
        }

        await ExecuteAsync(Due(await ReloadAsync(order)));

        var executions = (await ReloadAsync(order)).Executions.OrderBy(e => e.Id).ToList();
        Assert.Equal([(Run(Today.AddDays(-2)), 1), (Run(Today.AddDays(-1)), 1)],
            executions.Select(e => (e.ScheduledFor, e.AttemptNumber)));
    }

    // Izmjena naloga pročitana prije nego što je Worker platio termin ne smije vratiti taj termin: dobija konflikt
    [Fact]
    public async Task UpdateReadBeforeExecution_GetsConflict_AndTermIsNotPaidTwice()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));
        var message = Due(order);

        var workerRunsFirst = new BeforeFirstSave(async () => await ExecuteAsync(message));
        await using var context = database.CreateContext(workerRunsFirst);
        var service = new StandingOrderService(context, new FixedCurrentUser(owner.Id), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<StandingOrderService>.Instance);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => service.UpdateAsync(order.Id, new()
        {
            SourceCardId = from.Id,
            Amount = 35m,
            Frequency = StandingOrderFrequency.Daily,
            StartDate = order.StartDate,
        }));

        Assert.Equal(StandingOrderService.Conflict, exception.Message);
        var saved = await ReloadAsync(order);
        Assert.Equal(Run(Today.AddDays(1)), saved.NextExecutionAt);
        Assert.Equal(30m, await BalanceAsync(to));
    }

    // Istek kartice još nije obrađen (status je i dalje Active), a nalog je već dospio: novac ne smije otići
    [Fact]
    public async Task CardPastExpiry_DoesNotPay_EvenBeforeItsStatusChanges()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));
        await using (var context = database.CreateContext())
        {
            var card = await context.Cards.SingleAsync(c => c.Id == from.Id);
            card.ExpiresAt = Today.AddDays(-1);
            await context.SaveChangesAsync();
        }

        Assert.Equal(StandingOrderExecutionStatus.Failed, await ExecuteAsync(Due(order)));
        Assert.Equal(TransactionService.CardNotActive(from.Last4Digits),
            Assert.Single((await ReloadAsync(order)).Executions).FailureReason);
        Assert.Equal((100m, 0m), (await BalanceAsync(from), await BalanceAsync(to)));
    }

    // Admin otkazuje dok Worker izvršava termin. Ko prvi snimi, taj važi: ili je termin plaćen i otkazivanje dobija konflikt,
    // ili je nalog otkazan i Worker ga preskače
    [Fact]
    public async Task AdminCancellationAndExecution_AtSameTime_OnlyOneWins()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var order = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));
        var message = Due(order);
        StandingOrderService Orders(TorvinDbContext context) => new(context, new FixedCurrentUser(owner.Id),
            new FakeMessagePublisher(), new AuditService(context, new HttpContextAccessor()), NullLogger<StandingOrderService>.Instance);
        var cancel = new AdminCancelRequest { Reason = "Prijava prevare" };

        await using (var context = database.CreateContext(new BeforeFirstSave(async () => await ExecuteAsync(message))))
        {
            var exception = await Assert.ThrowsAsync<BusinessException>(() => Orders(context).CancelByAdminAsync(order.Id, cancel));
            Assert.Equal(StandingOrderService.Conflict, exception.Message);
        }

        Assert.Equal(30m, await BalanceAsync(to));

        // Obrnuto: dospio nalog je otkazan prije nego što je Worker stigao do poruke
        var second = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));
        var dueMessage = Due(second);
        await using (var context = database.CreateContext())
        {
            await Orders(context).CancelByAdminAsync(second.Id, cancel);
        }

        Assert.Null(await ExecuteAsync(dueMessage));
        Assert.Equal(StandingOrderStatus.Cancelled, (await ReloadAsync(second)).Status);
        Assert.Equal(30m, await BalanceAsync(to));
    }

    [Fact]
    public async Task OnceOrder_AfterSuccess_IsCompleted()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var start = Today.AddDays(-1);
        var order = await OrderAsync(owner, from, recipient, 40m, StandingOrderFrequency.Once, start, start);

        var result = await ExecuteAsync(Due(order));

        Assert.Equal(StandingOrderExecutionStatus.Succeeded, result);
        Assert.Equal(40m, await BalanceAsync(to));
        var saved = await ReloadAsync(order);
        Assert.Equal(StandingOrderStatus.Completed, saved.Status);
        Assert.Null(saved.NextExecutionAt);

        await using var check = database.CreateContext();
        var notification = await check.Notifications.SingleAsync(n => n.UserId == owner.Id);
        Assert.Contains("zadnji termin", notification.Message);
    }

    [Fact]
    public async Task PausedOrder_OrStaleTerm_IsSkipped()
    {
        var (owner, from, recipient, to) = await PartiesAsync(100m);
        var paused = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1),
            status: StandingOrderStatus.Paused);
        var active = await OrderAsync(owner, from, recipient, 30m, StandingOrderFrequency.Daily, Today.AddDays(-1));

        var pausedResult = await ExecuteAsync(Due(paused));
        var staleResult = await ExecuteAsync(Due(active) with { DueAt = Run(Today.AddDays(-2)) });

        Assert.Null(pausedResult);
        Assert.Null(staleResult);
        Assert.Equal(100m, await BalanceAsync(from));
        Assert.Empty((await ReloadAsync(paused)).Executions);
        Assert.Empty((await ReloadAsync(active)).Executions);
    }
}
