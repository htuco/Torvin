using System.Data.Common;
using System.Text;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Reports;
using Torvin.Services.Security;
using Torvin.Services.StandingOrders;

namespace Torvin.Tests;

// Stanja izvoda se računaju unazad od trenutnog balansa, a zbirove i filter mekog brisanja prevodi SQL Server
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class StatementSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static ReportService Reports(TorvinDbContext context, int userId) =>
        new(context, new FixedCurrentUser(userId), NullLogger<ReportService>.Instance);

    private static string Name(string prefix) => $"{prefix}.{Guid.NewGuid():N}"[..30];

    private static DateOnly Today => NextRunCalculator.LocalDate(DateTime.UtcNow);

    private static DateTime DaysAgo(int days) => DateTime.UtcNow.AddDays(-days);

    private static StatementSearchObject Search(int cardId, int fromDaysAgo, int toDaysAgo) =>
        new() { CardId = cardId, From = Today.AddDays(-fromDaysAgo), To = Today.AddDays(-toDaysAgo) };

    private static async Task<SavingsGoal> AddGoalAsync(TorvinDbContext context, Card card)
    {
        var goal = new SavingsGoal
        {
            UserId = card.UserId,
            CurrencyId = card.CurrencyId,
            Name = "Ljetovanje",
            TargetAmount = 500m,
        };
        context.SavingsGoals.Add(goal);
        await context.SaveChangesAsync();
        return goal;
    }

    private static void AddMovement(TorvinDbContext context, SavingsGoal goal, Card card, SavingsMovementType type,
        decimal amount, DateTime createdAt) =>
        context.SavingsMovements.Add(new SavingsMovement
        {
            SavingsGoalId = goal.Id,
            CardId = card.Id,
            Type = type,
            Amount = amount,
            CreatedAt = createdAt,
        });

    [Fact]
    public async Task Balances_FollowTransactionsAndSavings_AndIgnoreFailed()
    {
        int userId, cardId;
        await using (var context = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(context, Name("stm"), AppRoles.User);
            var other = await TestUsers.AddAsync(context, Name("oth"), AppRoles.User);
            userId = user.Id;
            var card = await TestCards.AddAsync(context, user, 1000m, last4: "3001");
            var second = await TestCards.AddAsync(context, user, 0m, last4: "3002");
            var theirs = await TestCards.AddAsync(context, other, 0m, last4: "3003");
            cardId = card.Id;

            // Prije perioda ne utiče ni na šta, a poslije perioda samo vraća krajnje stanje unazad
            await TestTransactions.AddAsync(context, theirs, card, 999m, createdAt: DaysAgo(20));
            await TestTransactions.AddAsync(context, theirs, card, 200m, createdAt: DaysAgo(8));
            await TestTransactions.AddAsync(context, card, theirs, 50m, statusCode: TransactionStatusCodes.Reversed,
                createdAt: DaysAgo(7));
            await TestTransactions.AddAsync(context, theirs, card, 50m, TransactionTypeCodes.Correction,
                createdAt: DaysAgo(6));
            await TestTransactions.AddAsync(context, card, theirs, 75m, statusCode: TransactionStatusCodes.Failed,
                createdAt: DaysAgo(6));
            await TestTransactions.AddAsync(context, card, second, 30m, TransactionTypeCodes.OwnCardTransfer,
                createdAt: DaysAgo(5));
            await TestTransactions.AddAsync(context, card, theirs, 40m, createdAt: DaysAgo(1));

            var goal = await AddGoalAsync(context, card);
            AddMovement(context, goal, card, SavingsMovementType.Deposit, 100m, DaysAgo(4));
            AddMovement(context, goal, card, SavingsMovementType.Withdrawal, 100m, DaysAgo(3));
            AddMovement(context, goal, card, SavingsMovementType.Deposit, 10m, DaysAgo(1));
            await context.SaveChangesAsync();
            // Obrisan cilj ne smije sakriti svoje pokrete
            await using var deleter = database.CreateContext();
            deleter.SavingsGoals.Remove(await deleter.SavingsGoals.SingleAsync(g => g.Id == goal.Id));
            await deleter.SaveChangesAsync();
        }

        await using var check = database.CreateContext();
        var reports = Reports(check, userId);
        var search = Search(cardId, 10, 2);
        var preview = await reports.GetStatementPreviewAsync(search);

        Assert.Equal(6, preview.Count);
        Assert.Equal(350m, preview.Incoming);
        Assert.Equal(180m, preview.Outgoing);
        Assert.Equal(170m, preview.Net);
        Assert.Equal(1050m, preview.ClosingBalance);
        Assert.Equal(880m, preview.OpeningBalance);

        var statement = await reports.BuildStatementAsync(search, CancellationToken.None);
        Assert.Equal(preview, statement.Summary);
        Assert.Equal([1080m, 1030m, 1080m, 1050m, 950m, 1050m], statement.Rows.Select(r => r.BalanceAfter));
        Assert.Equal("Kartica •••• 3002", statement.Rows[3].Description);
        Assert.Equal("Cilj štednje: Ljetovanje", statement.Rows[4].Description);

        var pdf = await reports.GetStatementPdfAsync(search);
        Assert.Equal("%PDF", Encoding.ASCII.GetString(pdf.Content, 0, 4));
        Assert.Equal($"izvod_3001_{search.From:yyyy-MM-dd}_{search.To:yyyy-MM-dd}.pdf", pdf.FileName);
    }

    [Fact]
    public async Task ForeignCard_IsNotFound_AndInvalidPeriodIsRejected()
    {
        int userId, ownId, foreignId;
        await using (var context = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(context, Name("stm"), AppRoles.User);
            var other = await TestUsers.AddAsync(context, Name("oth"), AppRoles.User);
            userId = user.Id;
            ownId = (await TestCards.AddAsync(context, user, 5m, last4: "3101")).Id;
            foreignId = (await TestCards.AddAsync(context, other, 5m, last4: "3102")).Id;
        }

        await using var check = database.CreateContext();
        var reports = Reports(check, userId);

        await Assert.ThrowsAsync<NotFoundException>(() => reports.GetStatementPreviewAsync(Search(foreignId, 5, 0)));
        await Assert.ThrowsAsync<NotFoundException>(() => reports.GetStatementPdfAsync(Search(foreignId, 5, 0)));
        await Assert.ThrowsAsync<ValidationException>(() => reports.GetStatementPreviewAsync(Search(ownId, 0, 5)));
        await Assert.ThrowsAsync<ValidationException>(() => reports.GetStatementPreviewAsync(Search(ownId, 5, -2)));

        var empty = await reports.GetStatementPreviewAsync(Search(ownId, 5, 0));
        Assert.Equal((0, 5m, 5m), (empty.Count, empty.OpeningBalance, empty.ClosingBalance));
        var pdf = await reports.GetStatementPdfAsync(Search(ownId, 5, 0));
        Assert.Equal("%PDF", Encoding.ASCII.GetString(pdf.Content, 0, 4));
    }

    // Knjiženje između čitanja balansa i čitanja stavki: izvod se čita ponovo, pa stanja ostaju tačna
    private sealed class BookAfterCardRead(Func<Task> book) : DbCommandInterceptor
    {
        private bool _done;

        public override async ValueTask<DbDataReader> ReaderExecutedAsync(DbCommand command,
            CommandExecutedEventData eventData, DbDataReader result, CancellationToken cancellationToken = default)
        {
            if (!_done && command.CommandText.Contains("[RowVersion]", StringComparison.Ordinal))
            {
                _done = true;
                await book();
            }

            return result;
        }
    }

    [Fact]
    public async Task BookingDuringRead_IsReadAgain()
    {
        int userId, cardId, theirId;
        await using (var context = database.CreateContext())
        {
            var user = await TestUsers.AddAsync(context, Name("stm"), AppRoles.User);
            var other = await TestUsers.AddAsync(context, Name("oth"), AppRoles.User);
            userId = user.Id;
            cardId = (await TestCards.AddAsync(context, user, 100m, last4: "3201")).Id;
            theirId = (await TestCards.AddAsync(context, other, 0m, last4: "3202")).Id;
        }

        async Task Book()
        {
            await using var writer = database.CreateContext();
            var card = await writer.Cards.SingleAsync(c => c.Id == cardId);
            var theirs = await writer.Cards.SingleAsync(c => c.Id == theirId);
            card.Balance += 25m;
            await writer.SaveChangesAsync();
            await TestTransactions.AddAsync(writer, theirs, card, 25m, createdAt: DateTime.UtcNow.AddMinutes(-1));
        }

        await using var probe = database.CreateContext();
        var options = new DbContextOptionsBuilder<TorvinDbContext>()
            .UseSqlServer(probe.Database.GetConnectionString())
            .AddInterceptors(new BookAfterCardRead(Book))
            .Options;
        await using var check = new TorvinDbContext(options);

        var preview = await Reports(check, userId).GetStatementPreviewAsync(Search(cardId, 1, 0));

        Assert.Equal((1, 100m, 125m), (preview.Count, preview.OpeningBalance, preview.ClosingBalance));
    }
}
