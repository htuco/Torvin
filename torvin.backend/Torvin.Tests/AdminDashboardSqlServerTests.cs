using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StandingOrders;

namespace Torvin.Tests;

// Dashboard i admin liste su agregacije i filteri koje mora prevesti SQL Server (GroupBy po statusu, valuti i satu,
// podupit anomalije). Baza je zajednička za kolekciju, pa dashboard testovi porede razliku prije i poslije svojih podataka
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class AdminDashboardSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static TransactionService Transactions(TorvinDbContext context) =>
        new(context, new FixedCurrentUser(0), new FakeMessagePublisher(), new AuditService(context, new HttpContextAccessor()),
            NullLogger<TransactionService>.Instance);

    private async Task<AdminDashboardResponse> DashboardAsync(AdminDashboardRange range)
    {
        await using var context = database.CreateContext();
        return await new AdminDashboardService(context, Transactions(context)).GetAsync(range);
    }

    private static string Name(string prefix) => $"{prefix}.{Guid.NewGuid():N}"[..30];

    [Fact]
    public async Task Dashboard_CountsUsersCardsAndTransactions()
    {
        var before = await DashboardAsync(AdminDashboardRange.Last7Days);
        await using (var context = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(context, Name("kpi"), AppRoles.User);
            await TestUsers.AddAsync(context, Name("kpu"), AppRoles.User, emailConfirmed: false);
            await TestUsers.AddAsync(context, Name("kpb"), AppRoles.User, isActive: false, emailConfirmed: false);
            await TestUsers.AddAsync(context, Name("kpa"), AppRoles.Admin);
            var from = await TestCards.AddAsync(context, user, 0m, last4: "6001");
            var to = await TestCards.AddAsync(context, user, 0m, CardStatusCodes.Blocked, last4: "6002");
            await TestCards.AddAsync(context, user, 0m, CardStatusCodes.Lost, last4: "6003");
            await TestCards.AddAsync(context, user, 0m, CardStatusCodes.Stolen, last4: "6004");
            await TestTransactions.AddAsync(context, from, to, 1m, createdAt: DateTime.UtcNow);
            await TestTransactions.AddAsync(context, from, to, 1m, statusCode: TransactionStatusCodes.Failed,
                createdAt: DateTime.UtcNow);
        }

        var after = await DashboardAsync(AdminDashboardRange.Last7Days);

        Assert.Equal(3, after.UserCount - before.UserCount);
        Assert.Equal(3, after.NewUsersThisMonth - before.NewUsersThisMonth);
        Assert.Equal(1, after.UnverifiedUserCount - before.UnverifiedUserCount);
        Assert.Equal(1, after.ActiveCardCount - before.ActiveCardCount);
        Assert.Equal(1, after.BlockedCardCount - before.BlockedCardCount);
        Assert.Equal(2, after.ReportedCardCount - before.ReportedCardCount);
        Assert.Equal(2, after.TransactionsToday - before.TransactionsToday);
        Assert.Equal(2, after.TransactionCount - before.TransactionCount);
        Assert.NotNull(after.FirstTransactionAt);
        Assert.InRange(after.RecentTransactions.Count, 2, AdminDashboardService.RecentTransactionCount);
    }

    // Promet su samo uspješne transakcije u BAM, bez prenosa između svojih kartica; prethodni period je iste dužine neposredno prije; ostale valute su napomena
    [Fact]
    public async Task Turnover_IsCompletedBamOnly_WithPreviousPeriodAndOtherCurrencies()
    {
        var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
        var inPeriod = BudgetMath.StartOfDayUtc(today.AddDays(-3)).AddHours(12);
        var inPrevious = BudgetMath.StartOfDayUtc(today.AddDays(-10)).AddHours(12);
        var beforePrevious = BudgetMath.StartOfDayUtc(today.AddDays(-20)).AddHours(12);

        var before = await DashboardAsync(AdminDashboardRange.Last7Days);
        await using (var context = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(context, Name("trn"), AppRoles.User);
            var bam = await TestCards.AddAsync(context, user, 0m, last4: "7001");
            var bam2 = await TestCards.AddAsync(context, user, 0m, last4: "7002");
            var usd = await TestCards.AddAsync(context, user, 0m, currencyCode: CurrencyCodes.USD, last4: "7003");
            await TestTransactions.AddAsync(context, bam, bam2, 100m, createdAt: inPeriod);
            await TestTransactions.AddAsync(context, bam, bam2, 40m, statusCode: TransactionStatusCodes.Reversed,
                createdAt: inPeriod);
            await TestTransactions.AddAsync(context, bam, bam2, 30m, statusCode: TransactionStatusCodes.Failed,
                createdAt: inPeriod);
            await TestTransactions.AddAsync(context, bam, bam2, 60m, TransactionTypeCodes.OwnCardTransfer,
                createdAt: inPeriod);
            // Povrat poništenog prenosa ne smije zamijeniti njegov promet
            await TestTransactions.AddAsync(context, bam2, bam, 40m, TransactionTypeCodes.Correction, createdAt: inPeriod);
            await TestTransactions.AddAsync(context, bam, bam2, 25m, createdAt: inPrevious);
            await TestTransactions.AddAsync(context, bam, bam2, 1000m, createdAt: beforePrevious);
            await TestTransactions.AddAsync(context, usd, usd, 9m, createdAt: inPeriod);
        }

        var after = await DashboardAsync(AdminDashboardRange.Last7Days);

        Assert.Equal(CurrencyCodes.BAM, after.TurnoverCurrencyCode);
        Assert.Equal(100m, after.Turnover - before.Turnover);
        Assert.Equal(25m, after.PreviousTurnover - before.PreviousTurnover);
        Assert.Equal(9m, Total(after, CurrencyCodes.USD) - Total(before, CurrencyCodes.USD));
        Assert.DoesNotContain(after.OtherCurrencyTurnover, t => t.CurrencyCode == CurrencyCodes.BAM);

        var day = today.AddDays(-3);
        Assert.Equal(100m, Volume(after, day).Amount - Volume(before, day).Amount);
        Assert.Equal(1, Volume(after, day).Count - Volume(before, day).Count);
    }

    // Grafikon ima svaki dan perioda (i dan bez prometa), a transakcija u 23:30 lokalno pripada tom lokalnom danu, iako
    // je u UTC-u već drugi sat ili dan
    [Fact]
    public async Task Volume_HasEveryLocalDay_AndPlacesLateEveningInTheLocalDay()
    {
        var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
        var day = today.AddDays(-2);
        var lateEvening = BudgetMath.StartOfDayUtc(day.AddDays(1)).AddMinutes(-30);

        var before = await DashboardAsync(AdminDashboardRange.Last7Days);
        await using (var context = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(context, Name("vol"), AppRoles.User);
            var from = await TestCards.AddAsync(context, user, 0m, last4: "8001");
            var to = await TestCards.AddAsync(context, user, 0m, last4: "8002");
            await TestTransactions.AddAsync(context, from, to, 12.34m, createdAt: lateEvening);
        }

        var after = await DashboardAsync(AdminDashboardRange.Last7Days);

        Assert.Equal(Enumerable.Range(0, 7).Select(i => today.AddDays(i - 6)), after.Volume.Select(v => v.Date));
        Assert.Equal(today.AddDays(-6), after.PeriodFrom);
        Assert.Equal(12.34m, Volume(after, day).Amount - Volume(before, day).Amount);
        Assert.Equal(0m, Volume(after, day.AddDays(1)).Amount - Volume(before, day.AddDays(1)).Amount);
        Assert.Single((await DashboardAsync(AdminDashboardRange.Today)).Volume);
    }

    [Fact]
    public async Task AdminTransactions_FilterAnySide_AndCarryAnomalyScore()
    {
        int senderId, receiverId, receiverCardId, flaggedId, plainId;
        var receiverName = Name("prm");
        var senderName = Name("pos");
        await using (var context = database.CreateContext())
        {
            var sender = await TestUsers.AddAsync(context, senderName, AppRoles.User);
            var receiver = await TestUsers.AddAsync(context, receiverName, AppRoles.User);
            senderId = sender.Id;
            receiverId = receiver.Id;
            var from = await TestCards.AddAsync(context, sender, 0m, last4: "9001");
            var to = await TestCards.AddAsync(context, receiver, 0m, last4: "9002");
            receiverCardId = to.Id;
            flaggedId = (await TestTransactions.AddAsync(context, from, to, 500m)).Id;
            plainId = (await TestTransactions.AddAsync(context, from, to, 5m)).Id;
            context.TransactionAnomalies.AddRange(
                new TransactionAnomaly { TransactionId = flaggedId, Score = 0.81m, IsAnomaly = true },
                new TransactionAnomaly { TransactionId = plainId, Score = 0.10m, IsAnomaly = false });
            await context.SaveChangesAsync();
        }

        await using var check = database.CreateContext();
        var service = Transactions(check);

        var bySender = await service.GetAllAsync(new AdminTransactionSearchObject { UserId = senderId });
        var byReceiver = await service.GetAllAsync(new AdminTransactionSearchObject { UserId = receiverId });
        var byCard = await service.GetAllAsync(new AdminTransactionSearchObject { CardId = receiverCardId });
        Assert.Equal([plainId, flaggedId], bySender.Items.Select(t => t.Id));
        Assert.Equal([plainId, flaggedId], byReceiver.Items.Select(t => t.Id));
        Assert.Equal([plainId, flaggedId], byCard.Items.Select(t => t.Id));

        var byName = await service.GetAllAsync(new AdminTransactionSearchObject { Fts = receiverName, AmountFrom = 100m });
        var flagged = Assert.Single(byName.Items);
        Assert.Equal(flaggedId, flagged.Id);
        Assert.Equal(0.81m, flagged.AnomalyScore);
        Assert.Equal("9001", flagged.SenderCardLast4);
        Assert.Equal("9002", flagged.ReceiverCardLast4);
        Assert.Null((await service.GetByIdAsync(plainId)).AnomalyScore);

        // Puno ime ("Ime Prezime") obje strane, kako ga admin upiše u filter korisnika
        var byFullReceiver = await service.GetAllAsync(new AdminTransactionSearchObject { Fts = $"Test {receiverName}" });
        var byFullSender = await service.GetAllAsync(new AdminTransactionSearchObject { Fts = $"Test {senderName}" });
        Assert.Equal([plainId, flaggedId], byFullReceiver.Items.Select(t => t.Id));
        Assert.Equal([plainId, flaggedId], byFullSender.Items.Select(t => t.Id));

        await Assert.ThrowsAsync<NotFoundException>(() => service.GetByIdAsync(int.MaxValue));
        var invalid = await Assert.ThrowsAsync<ValidationException>(() => service.GetAllAsync(
            new AdminTransactionSearchObject { AmountFrom = 10m, AmountTo = 1m }));
        Assert.Equal([TransactionService.AmountRangeInvalid], invalid.Errors["amountTo"]);
    }

    [Fact]
    public async Task AdminMoneyRequests_FilterByEitherSideAndStatus()
    {
        int requesterId, payerId, pendingId, paidId;
        await using (var context = database.CreateContext())
        {
            var requester = await TestUsers.AddAsync(context, Name("req"), AppRoles.User);
            var payer = await TestUsers.AddAsync(context, Name("pay"), AppRoles.User);
            requesterId = requester.Id;
            payerId = payer.Id;
            var bamId = await context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync();
            var pending = new MoneyRequest { RequesterUserId = requesterId, PayerUserId = payerId, Amount = 20m, CurrencyId = bamId };
            var paid = new MoneyRequest
            {
                RequesterUserId = requesterId, PayerUserId = payerId, Amount = 30m, CurrencyId = bamId,
                Status = MoneyRequestStatus.Paid, RespondedAt = DateTime.UtcNow,
            };
            context.MoneyRequests.AddRange(pending, paid);
            await context.SaveChangesAsync();
            pendingId = pending.Id;
            paidId = paid.Id;
        }

        await using var check = database.CreateContext();
        var service = new MoneyRequestService(check, new FixedCurrentUser(0), new FakeMessagePublisher(),
            new AuditService(check, new HttpContextAccessor()), NullLogger<MoneyRequestService>.Instance);

        var byPayer = await service.GetAllAsync(new AdminMoneyRequestSearchObject { UserId = payerId });
        Assert.Equal([paidId, pendingId], byPayer.Items.Select(r => r.Id));
        var paidOnly = Assert.Single((await service.GetAllAsync(
            new AdminMoneyRequestSearchObject { UserId = requesterId, Status = MoneyRequestStatus.Paid })).Items);
        Assert.Equal(paidId, paidOnly.Id);
        Assert.Equal(requesterId, paidOnly.RequesterUserId);
        Assert.Equal(payerId, paidOnly.PayerUserId);
        Assert.Equal(20m, (await service.GetByIdAsync(pendingId)).Amount);
    }

    private static decimal Total(AdminDashboardResponse dashboard, string currencyCode) =>
        dashboard.OtherCurrencyTurnover.FirstOrDefault(t => t.CurrencyCode == currencyCode)?.Total ?? 0m;

    private static AdminDailyVolumeResponse Volume(AdminDashboardResponse dashboard, DateOnly day) =>
        dashboard.Volume.Single(v => v.Date == day);
}
