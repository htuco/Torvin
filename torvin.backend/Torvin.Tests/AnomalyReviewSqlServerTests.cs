using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Dva admina istovremeno pregledaju istu transakciju: vrijedi prvi ishod, a drugi dobije poruku. Uz to se filter po
// pregledu mora prevesti u SQL
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class AnomalyReviewSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static AnomalyService Service(TorvinDbContext context, int adminId) =>
        new(context, new FixedCurrentUser(adminId), new AuditService(context, new HttpContextAccessor()),
            NullLogger<AnomalyService>.Instance);

    [Fact]
    public async Task TwoAdminsAtSameTime_FirstOutcomeStays()
    {
        int firstAdmin, secondAdmin, senderId, anomalyId;
        await using (var setup = database.CreateContext())
        {
            async Task<User> AddUserAsync(string role) => await TestUsers.AddAsync(setup, $"preg.{Guid.NewGuid():N}"[..30], role);
            firstAdmin = (await AddUserAsync(AppRoles.Admin)).Id;
            secondAdmin = (await AddUserAsync(AppRoles.Admin)).Id;
            var sender = await AddUserAsync(AppRoles.User);
            senderId = sender.Id;
            var from = await TestCards.AddAsync(setup, sender, 5000m, last4: "3131");
            var to = await TestCards.AddAsync(setup, await AddUserAsync(AppRoles.User), 0m, last4: "3232");
            var transaction = await TestTransactions.AddAsync(setup, from, to, 2500m);
            var anomaly = new TransactionAnomaly { TransactionId = transaction.Id, Score = 0.80m, AmountScore = 0.80m, IsAnomaly = true };
            setup.TransactionAnomalies.Add(anomaly);
            await setup.SaveChangesAsync();
            anomalyId = anomaly.Id;
        }

        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, firstAdmin).ReviewAsync(anomalyId, new AnomalyReviewRequest { Outcome = AnomalyReviewOutcome.Cleared });
        });
        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() => Service(context, secondAdmin).ReviewAsync(anomalyId,
            new AnomalyReviewRequest { Outcome = AnomalyReviewOutcome.Suspicious, Note = "Provjeriti karticu" }));

        Assert.Equal(AnomalyService.AlreadyReviewed, exception.Message);
        await using var check = database.CreateContext();
        var stored = await check.TransactionAnomalies.AsNoTracking().SingleAsync(a => a.Id == anomalyId);
        Assert.Equal((AnomalyReviewOutcome.Cleared, firstAdmin), (stored.ReviewOutcome, stored.ReviewedByUserId));
        Assert.Equal(1, await check.AuditLogs.CountAsync(a => a.Action == AuditActions.AnomalyReviewed && a.EntityId == anomalyId));

        var service = Service(check, firstAdmin);
        Assert.Single((await service.GetAllAsync(new AnomalySearchObject { UserId = senderId, Reviewed = true })).Items);
        Assert.Empty((await service.GetAllAsync(new AnomalySearchObject { UserId = senderId, Reviewed = false })).Items);
    }
}
