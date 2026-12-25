using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Reports;
using Torvin.Services.Security;
using Torvin.Services.Services;
using Torvin.Services.StandingOrders;

namespace Torvin.Tests;

// Dopuna nad pravim SQL Serverom: istovremenost, rollback i upiti koje mora prevesti baza (promet, izvod, izvještaj)
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class CardTopUpSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class FailOnAuditSave : SaveChangesInterceptor
    {
        public override ValueTask<InterceptionResult<int>> SavingChangesAsync(DbContextEventData eventData,
            InterceptionResult<int> result, CancellationToken cancellationToken = default) =>
            eventData.Context!.ChangeTracker.Entries<AuditLog>().Any(e => e.State == EntityState.Added)
                ? throw new DbUpdateException("Simuliran pad drugog koraka.")
                : ValueTask.FromResult(result);
    }

    private static TransactionService Service(TorvinDbContext context, int userId, FakeMessagePublisher? publisher = null) =>
        new(context, new FixedCurrentUser(userId), publisher ?? new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);

    private static CardTopUpRequest TopUp(decimal amount) => new() { Amount = amount, Reason = "Uplata na šalteru" };

    private async Task<(int AdminId, int OwnerId, int CardId)> CardAsync()
    {
        await using var context = database.CreateContext();
        var admin = await TestUsers.AddAsync(context, $"dpa.{Guid.NewGuid():N}"[..30], AppRoles.Admin);
        var owner = await TestUsers.AddAsync(context, $"dpk.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var card = await TestCards.AddAsync(context, owner, 10m, last4: "5901");
        return (admin.Id, owner.Id, card.Id);
    }

    private async Task<(decimal Balance, int Transactions)> StateAsync(int cardId)
    {
        await using var context = database.CreateContext();
        return (await context.Cards.Where(c => c.Id == cardId).Select(c => c.Balance).SingleAsync(),
            await context.Transactions.CountAsync(t => t.ReceiverCardId == cardId));
    }

    [Fact]
    public async Task TwoTopUpsAtOnce_SecondGetsConflict_AndNoMoneyIsLost()
    {
        var (adminId, _, cardId) = await CardAsync();

        // Obje dopune pročitaju balans 10. Bez RowVersion bi zadnja pregazila prvu, a obje transakcije bi ostale
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, adminId).TopUpAsync(cardId, TopUp(70m));
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => Service(context, adminId).TopUpAsync(cardId, TopUp(40m)));

        Assert.Equal(CardService.Conflict, exception.Message);
        Assert.Equal((80m, 1), await StateAsync(cardId));
    }

    [Fact]
    public async Task WhenAuditFails_EverythingIsRolledBack()
    {
        var (adminId, _, cardId) = await CardAsync();
        var publisher = new FakeMessagePublisher();

        await using var context = database.CreateContext(new FailOnAuditSave());
        await Assert.ThrowsAsync<BusinessException>(() => Service(context, adminId, publisher).TopUpAsync(cardId, TopUp(40m)));

        Assert.Equal((10m, 0), await StateAsync(cardId));
        Assert.Empty(publisher.Published);
    }

    [Fact]
    public async Task TopUp_IsNotTurnover_AndReportsShowAdministratorAsSource()
    {
        var (adminId, ownerId, cardId) = await CardAsync();
        await using var context = database.CreateContext();
        var service = Service(context, adminId);
        var dashboard = new AdminDashboardService(context, service);
        var before = await dashboard.GetAsync(AdminDashboardRange.Today);

        await service.TopUpAsync(cardId, TopUp(40m));

        var after = await dashboard.GetAsync(AdminDashboardRange.Today);
        Assert.Equal(before.Turnover, after.Turnover);
        Assert.Equal(before.Volume.Sum(d => d.Amount), after.Volume.Sum(d => d.Amount));
        Assert.Equal(before.TransactionCount + 1, after.TransactionCount);

        var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
        var reports = new ReportService(context, new FixedCurrentUser(ownerId), NullLogger<ReportService>.Instance);
        var statement = await reports.BuildStatementAsync(
            new StatementSearchObject { CardId = cardId, From = today, To = today }, CancellationToken.None);
        var row = Assert.Single(statement.Rows);
        Assert.Equal((40m, 50m, ReportService.TopUpSource, "Dopuna"),
            (row.Amount, row.BalanceAfter, row.Description, row.TypeName));
        Assert.Equal(10m, statement.Summary.OpeningBalance);

        var report = await reports.BuildTransactionReportAsync(
            new AdminTransactionSearchObject { UserId = ownerId }, CancellationToken.None);
        Assert.Equal(ReportService.TopUpSource, Assert.Single(report.Rows).SenderName);

        // Smjer prevodi baza: na kartici i u cijeloj historiji je priliv
        var mine = Service(context, ownerId);
        Assert.Equal(TransactionDirection.Received,
            Assert.Single((await mine.GetMineAsync(new TransactionSearchObject { CardId = cardId })).Items).Direction);
        Assert.Equal(0, (await mine.GetMineAsync(new TransactionSearchObject { Direction = TransactionDirection.Sent })).TotalCount);
    }
}
