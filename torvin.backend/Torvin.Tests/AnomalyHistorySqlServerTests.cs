using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Services.Anomalies;

namespace Torvin.Tests;

// Upit istorije nad pravim SQL Serverom: GroupBy po konstanti s Count(uslov), Sum kvadrata i Contains nad satom mora se
// prevesti u jedan SQL upit (baza u memoriji ga izvrši u memoriji i to ne dokazuje). Seed zove isti upit pri startu
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class AnomalyHistorySqlServerTests(SqlServerFixture database)
{
    [Fact]
    public async Task LoadHistory_TranslatesToSql_AndAggregates()
    {
        await using var context = database.CreateContext();
        var me = await TestUsers.AddAsync(context, $"hist.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var friend = await TestUsers.AddAsync(context, $"hist.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var card = await TestCards.AddAsync(context, me, 5000m, last4: "1111");
        var friendCard = await TestCards.AddAsync(context, friend, 0m, last4: "2222");
        var now = new DateTime(2026, 6, 10, 14, 30, 0, DateTimeKind.Utc);
        await TestTransactions.AddAsync(context, card, friendCard, 100m, createdAt: now.AddDays(-10).AddHours(1));
        await TestTransactions.AddAsync(context, card, friendCard, 300m, createdAt: now.AddMinutes(-20));
        await TestTransactions.AddAsync(context, card, friendCard, 999m, createdAt: now.AddDays(-91));
        var current = await TestTransactions.AddAsync(context, card, friendCard, 50m, createdAt: now);

        var history = await AnomalyDetector.LoadHistoryAsync(context, current, default);

        Assert.Equal(new AnomalyHistory(2, 400m, 100m * 100m + 300m * 300m, RecentCount: 1, SameHourCount: 2,
            ToRecipientCount: 2), history);
    }
}
