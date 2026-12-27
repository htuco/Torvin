using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Services.Database;
using Torvin.Services.Seed;
using Torvin.Services.Security;

namespace Torvin.Tests;

// Seed se izvrši jednom za sve testove (hashiranje lozinki traje), a svaki test provjerava jedno pravilo
public sealed class SeededDatabase : IAsyncLifetime
{
    public DbContextOptions<TorvinDbContext> Options { get; } = TestDatabase.CreateOptions();

    public async Task InitializeAsync()
    {
        await using var context = new TorvinDbContext(Options);
        await context.Database.EnsureCreatedAsync();
        await new DataSeeder(context, TestAnomalies.Detector(), NullLogger<DataSeeder>.Instance).SeedAsync();
    }

    public Task DisposeAsync() => Task.CompletedTask;
}

public class DataSeederTests(SeededDatabase database) : IClassFixture<SeededDatabase>
{
    private TorvinDbContext NewContext() => new(database.Options);

    // Pet sumnjivih noćnih transakcija novom primaocu (Harun) detektor označi, a nijednu običnu. Svaki analiziran trošak ima
    // zapis sa skorom i doprinosom signala, čiji je zbir skor (svaki doprinos je zaokružen na dvije decimale)
    [Fact]
    public async Task SuspiciousTransactions_AreFlaggedByDetector()
    {
        await using var context = NewContext();

        var anomalies = await context.TransactionAnomalies.AsNoTracking()
            .Select(a => new { a.IsAnomaly, a.Score, a.AmountScore, a.FrequencyScore, a.TimeScore, a.RecipientScore,
                Receiver = a.Transaction.ReceiverUser.Username })
            .ToListAsync();
        var toHarun = anomalies.Where(a => a.Receiver == "harun.zukic").ToList();

        Assert.Equal(5, toHarun.Count);
        Assert.All(toHarun, a => Assert.True(a.IsAnomaly));
        Assert.All(anomalies, a => Assert.InRange(a.AmountScore + a.FrequencyScore + a.TimeScore + a.RecipientScore,
            a.Score - 0.02m, a.Score + 0.02m));
        Assert.Equal(5, anomalies.Count(a => a.IsAnomaly));
        Assert.Equal(5, await context.Notifications.CountAsync(n => n.Type == NotificationType.Anomaly
            && n.Message.Contains("Harun Zukić")));
    }

    // Desktop ima šta pokazati u oba filtera: dvije pregledane, s oba ishoda i audit zapisom, i tri koje čekaju
    [Fact]
    public async Task Anomalies_HaveReviewedAndWaiting()
    {
        await using var context = NewContext();

        var flagged = await context.TransactionAnomalies.AsNoTracking().Where(a => a.IsAnomaly).ToListAsync();
        var reviewed = flagged.Where(a => a.ReviewOutcome is not null).ToList();

        Assert.Equal((5, 2), (flagged.Count, reviewed.Count));
        Assert.Equal(new AnomalyReviewOutcome?[] { AnomalyReviewOutcome.Cleared, AnomalyReviewOutcome.Suspicious },
            reviewed.OrderBy(a => a.ReviewOutcome).Select(a => a.ReviewOutcome));
        Assert.All(reviewed, a => Assert.True(a.ReviewedByUserId is not null && a.ReviewedAt > a.CreatedAt && a.ReviewedAt < DateTime.UtcNow));
        var audited = await context.AuditLogs.Where(a => a.Action == AuditActions.AnomalyReviewed).Select(a => a.EntityId).ToListAsync();
        Assert.Equal(reviewed.Select(a => a.Id).Order(), audited.Order());
    }

    [Fact]
    public async Task DemoUsers_ExistWithRolesAndPassword()
    {
        await using var context = NewContext();

        var desktop = await context.Users.Include(u => u.Role).SingleAsync(u => u.Username == "desktop");
        var mobile = await context.Users.Include(u => u.Role).SingleAsync(u => u.Username == "mobile");
        var mobilePassword = await context.UserPasswords.SingleAsync(p => p.UserId == mobile.Id);

        Assert.Equal(AppRoles.Admin, desktop.Role.Name);
        Assert.Equal(AppRoles.User, mobile.Role.Name);
        Assert.True(PasswordHasher.Verify(DataSeeder.DemoPassword, mobilePassword.PasswordHash));
        Assert.True(await context.Users.CountAsync() >= 7);
    }

    // Račun za pregled rada se odmah može prijaviti na mobilnu i poslati novac, a dopuna ima audit zapis kao i svaka druga
    [Theory]
    [InlineData("elmir.babovic@edu.fit.ba", "Elmir Babović")]
    [InlineData("denis.music@edu.fit.ba", "Denis Mušić")]
    [InlineData("amel.music@edu.fit.ba", "Amel Musić")]
    [InlineData("adil.joldic@edu.fit.ba", "Adil Joldić")]
    [InlineData("korisnik1@torvin.local", "Korisnik Prvi")]
    [InlineData("korisnik2@torvin.local", "Korisnik Drugi")]
    [InlineData("korisnik3@torvin.local", "Korisnik Treći")]
    public async Task ReviewAccounts_CanSignInAndHaveMoney(string email, string fullName)
    {
        await using var context = NewContext();

        var user = await context.Users.Include(u => u.Role).SingleAsync(u => u.Email == email);
        var password = await context.UserPasswords.SingleAsync(p => p.UserId == user.Id);
        var card = await context.Cards.Include(c => c.CardStatus).SingleAsync(c => c.UserId == user.Id);
        var topUp = await context.Transactions.SingleAsync(t => t.ReceiverCardId == card.Id);

        Assert.Equal((email.Split('@')[0], fullName), (user.Username, $"{user.FirstName} {user.LastName}"));
        Assert.Equal(AppRoles.User, user.Role.Name);
        Assert.True(user.IsActive && user.EmailConfirmed);
        Assert.True(PasswordHasher.Verify(DataSeeder.DemoPassword, password.PasswordHash));
        Assert.Equal((CardStatusCodes.Active, true, 1000m), (card.CardStatus.Code, card.IsDefault, card.Balance));
        Assert.True(await context.AuditLogs.AnyAsync(a => a.Action == AuditActions.CardTopUp && a.EntityId == topUp.Id));
    }

    [Fact]
    public async Task Transactions_CoverThreeMonthsAndAllCategories()
    {
        await using var context = NewContext();
        var transactions = await context.Transactions.ToListAsync();

        Assert.True(transactions.Count >= 50);
        Assert.True(transactions.Select(t => (t.CreatedAt.Year, t.CreatedAt.Month)).Distinct().Count() >= 3);
        Assert.Equal(
            await context.TransactionCategories.CountAsync(),
            transactions.Where(t => t.TransactionCategoryId is not null).Select(t => t.TransactionCategoryId).Distinct().Count());
        Assert.All(transactions, t => Assert.True(t.CreatedAt <= DateTime.UtcNow));
    }

    [Fact]
    public async Task MobileMainCard_BalanceMatchesHistory()
    {
        await using var context = NewContext();
        var card = await context.Cards.SingleAsync(c => c.User.Username == "mobile" && c.IsDefault);
        var moved = await context.Transactions
            .Where(t => t.TransactionStatus.Code != TransactionStatusCodes.Failed)
            .Where(t => t.SenderCardId == card.Id || t.ReceiverCardId == card.Id)
            .ToListAsync();
        var savings = await context.SavingsMovements.IgnoreQueryFilters().Where(m => m.CardId == card.Id).ToListAsync();

        var expected = DataSeeder.MobileMainInitialBalance
            + moved.Where(t => t.ReceiverCardId == card.Id).Sum(t => t.Amount)
            - moved.Where(t => t.SenderCardId == card.Id).Sum(t => t.Amount)
            - savings.Sum(m => m.Type == SavingsMovementType.Deposit ? m.Amount : -m.Amount);

        Assert.Equal(expected, card.Balance);
    }

    [Fact]
    public async Task Cards_AreNotNegativeAndCoverAllStatusesAndTypes()
    {
        await using var context = NewContext();
        var cards = await context.Cards.ToListAsync();

        Assert.All(cards, c => Assert.True(c.Balance >= 0));
        Assert.Equal(await context.CardStatuses.CountAsync(), cards.Select(c => c.CardStatusId).Distinct().Count());
        Assert.Equal(await context.CardTypes.CountAsync(), cards.Select(c => c.CardTypeId).Distinct().Count());
    }

    [Fact]
    public async Task Requests_ExistInEveryState()
    {
        await using var context = NewContext();

        Assert.Equal(Enum.GetValues<MoneyRequestStatus>().Length,
            await context.MoneyRequests.Select(r => r.Status).Distinct().CountAsync());
        Assert.Equal(Enum.GetValues<ReversalRequestStatus>().Length,
            await context.ReversalRequests.Select(r => r.Status).Distinct().CountAsync());
        Assert.Equal(Enum.GetValues<StandingOrderStatus>().Length,
            await context.StandingOrders.Select(o => o.Status).Distinct().CountAsync());
        // Svi tipovi notifikacija, i anomalija (seed je računa istim detektorom kao Worker)
        Assert.Equal(Enum.GetValues<NotificationType>().Length,
            await context.Notifications.Select(n => n.Type).Distinct().CountAsync());
        Assert.Equal(await context.TransactionStatuses.CountAsync(),
            await context.Transactions.Select(t => t.TransactionStatusId).Distinct().CountAsync());
    }

    // Seedane notifikacije zahtjeva prave isti tekst kao Worker: odbijanje nosi razlog, a otkazivanje ide platiocu
    [Fact]
    public async Task MoneyRequestNotifications_MatchWorkerTemplates()
    {
        await using var context = NewContext();
        var rejected = await context.MoneyRequests.AsNoTracking().SingleAsync(r => r.Status == MoneyRequestStatus.Rejected);
        var cancelled = await context.MoneyRequests.AsNoTracking().SingleAsync(r => r.Status == MoneyRequestStatus.Cancelled);
        var notifications = context.Notifications.AsNoTracking().Where(n => n.Type == NotificationType.MoneyRequest);

        var rejectedNotification = await notifications.SingleAsync(n => n.RelatedEntityId == rejected.Id);
        var cancelledNotification = await notifications.SingleAsync(n => n.RelatedEntityId == cancelled.Id);

        Assert.Equal(rejected.RequesterUserId, rejectedNotification.UserId);
        Assert.EndsWith($"Razlog: {rejected.RejectionReason}", rejectedNotification.Message);
        Assert.Equal(cancelled.PayerUserId, cancelledNotification.UserId);
        Assert.Equal("Zahtjev otkazan", cancelledNotification.Title);
    }

    // Svaki zahtjev za novac koji nije na čekanju ima trag prelaza, kao da je prošao kroz API: plaćen ima prihvatanje i
    // plaćanje, a odbijen nosi razlog
    [Fact]
    public async Task MoneyRequests_HaveAuditTrailOfTheirTransitions()
    {
        await using var context = NewContext();
        var requests = await context.MoneyRequests.AsNoTracking().ToListAsync();
        var audits = await context.AuditLogs.AsNoTracking()
            .Where(a => a.Action == AuditActions.MoneyRequestStatusChanged && a.EntityType == "MoneyRequest")
            .ToListAsync();

        foreach (var request in requests)
        {
            var trail = audits.Where(a => a.EntityId == request.Id).ToList();
            var expected = request.Status switch
            {
                MoneyRequestStatus.Pending => 0,
                MoneyRequestStatus.Paid => 2,
                _ => 1,
            };
            Assert.Equal(expected, trail.Count);
            var expectedActor = request.Status == MoneyRequestStatus.Cancelled ? request.RequesterUserId : request.PayerUserId;
            Assert.All(trail, a => Assert.Equal(expectedActor, a.ActorUserId));
        }

        var rejected = requests.Single(r => r.Status == MoneyRequestStatus.Rejected);
        var rejectedAudit = audits.Single(a => a.EntityId == rejected.Id);
        using var newValues = JsonDocument.Parse(rejectedAudit.NewValues!);
        Assert.Equal(rejected.RejectionReason, newValues.RootElement.GetProperty("RejectionReason").GetString());
    }

    // Historija statusa na desktopu se čita iz audit traga, pa ga ima svaka kartica koja je izašla iz upotrebe
    [Fact]
    public async Task CardsOutOfUse_HaveAuditTrailOfTheirStatus()
    {
        await using var context = NewContext();
        var cards = await context.Cards.AsNoTracking().Include(c => c.CardStatus)
            .Where(c => c.CardStatus.Code != CardStatusCodes.Active && c.CardStatus.Code != CardStatusCodes.Pending)
            .ToListAsync();
        var audits = await context.AuditLogs.AsNoTracking().Where(a => a.EntityType == "Card").ToListAsync();

        Assert.NotEmpty(cards);
        Assert.Equal(cards.Count, audits.Count);
        foreach (var card in cards)
        {
            var audit = Assert.Single(audits, a => a.EntityId == card.Id);
            Assert.Equal($$"""{"Status":"{{card.CardStatus.Code}}"}""", audit.NewValues);
            Assert.True(audit.CreatedAt > card.CreatedAt);
        }
    }

    // Isti trag kao kroz API: podnošenje od podnosioca za svaki zahtjev, pa otkazivanje (podnosilac) ili odluka (admin)
    [Fact]
    public async Task EveryReversal_HasRequestedAudit_AndItsTransition()
    {
        await using var context = NewContext();
        var reversals = await context.ReversalRequests.AsNoTracking().ToListAsync();
        var audits = await context.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "ReversalRequest")
            .ToListAsync();

        foreach (var reversal in reversals)
        {
            var trail = audits.Where(a => a.EntityId == reversal.Id).ToList();
            var requested = Assert.Single(trail, a => a.Action == AuditActions.ReversalRequested);
            Assert.Equal(reversal.RequestedByUserId, requested.ActorUserId);
            Assert.Equal(reversal.CreatedAt, requested.CreatedAt);

            var transitions = trail.Where(a => a.Action != AuditActions.ReversalRequested).ToList();
            if (reversal.Status == ReversalRequestStatus.Pending)
            {
                Assert.Empty(transitions);
                continue;
            }

            var transition = Assert.Single(transitions);
            Assert.Equal(reversal.Status == ReversalRequestStatus.Cancelled ? reversal.RequestedByUserId : reversal.DecidedByUserId,
                transition.ActorUserId);
            Assert.True(transition.CreatedAt > requested.CreatedAt);
        }
    }

    [Fact]
    public async Task ApprovedReversal_HasCorrectiveTransaction()
    {
        await using var context = NewContext();
        var approved = await context.ReversalRequests
            .Include(r => r.Transaction).ThenInclude(t => t.TransactionStatus)
            .Include(r => r.CorrectiveTransaction)
            .Where(r => r.Status == ReversalRequestStatus.Approved)
            .ToListAsync();

        Assert.NotEmpty(approved);
        Assert.All(approved, r =>
        {
            Assert.Equal(TransactionStatusCodes.Reversed, r.Transaction.TransactionStatus.Code);
            Assert.Equal(r.Transaction.Amount, r.CorrectiveTransaction!.Amount);
            Assert.Equal(r.TransactionId, r.CorrectiveTransaction.OriginalTransactionId);
        });
    }

    [Fact]
    public async Task SavingsGoal_CurrentAmountIsSumOfMovements()
    {
        await using var context = NewContext();
        var goals = await context.SavingsGoals.Include(g => g.Movements).ToListAsync();

        Assert.True(goals.Count >= 4);
        Assert.All(goals, g => Assert.Equal(
            g.Movements.Sum(m => m.Type == SavingsMovementType.Deposit ? m.Amount : -m.Amount), g.CurrentAmount));
    }

    [Fact]
    public async Task NewsAndAvatars_HaveImages()
    {
        await using var context = NewContext();

        var news = await context.News.ToListAsync();
        Assert.True(news.Count >= 5);
        Assert.All(news, n => Assert.True(n.Image.Length > 0));
        Assert.True(await context.Users.CountAsync(u => u.ProfileImage != null) >= 5);
        Assert.True(await context.Users.AllAsync(u => u.ProfileImage != null == (u.PhotoKey != null)));
        Assert.True(await context.Users.Where(u => u.Role.Name != AppRoles.User).AllAsync(u => u.PhotoKey != null));
    }

    [Fact]
    public async Task SecondRun_DoesNotDuplicate()
    {
        await using var context = NewContext();
        var usersBefore = await context.Users.CountAsync();

        await new DataSeeder(context, TestAnomalies.Detector(), NullLogger<DataSeeder>.Instance).SeedAsync();

        Assert.Equal(usersBefore, await context.Users.CountAsync());
    }

    [Fact]
    public async Task SystemAdministrator_IsAddedToDatabaseThatAlreadyHasUsers()
    {
        await using var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        await TestUsers.AddAsync(context, "postojeci", AppRoles.Admin);

        await new DataSeeder(context, TestAnomalies.Detector(), NullLogger<DataSeeder>.Instance).SeedAsync();

        var added = await context.Users.SingleAsync(u => u.Role.Name == AppRoles.SystemAdmin);
        Assert.Equal(DataSeeder.SystemAdministratorUsername, added.Username);
        Assert.False(added.MustChangePassword);
        Assert.Equal(2, await context.Users.CountAsync());
    }

    [Fact]
    public async Task SystemAdministrator_IsSkippedWhenUsernameIsTaken()
    {
        await using var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        await TestUsers.AddAsync(context, DataSeeder.SystemAdministratorUsername, AppRoles.User);

        await new DataSeeder(context, TestAnomalies.Detector(), NullLogger<DataSeeder>.Instance).SeedAsync();

        Assert.Equal(1, await context.Users.CountAsync());
    }
}
