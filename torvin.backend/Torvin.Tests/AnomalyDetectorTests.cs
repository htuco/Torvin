using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Services.Anomalies;
using Torvin.Services.Database.Entities;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Detektor anomalija bez baze (signali, skor, prag, hladni start) i upit istorije nad bazom u memoriji. Testovi po signalu
// dokazuju upute §2.4: kad se promijeni samo ulaz jednog signala, mijenja se samo njegov doprinos i skor
public class AnomalyDetectorTests
{
    // Obrazac: 30 troškova u 90 dana, prosjek 100, devijacija 20, 10 u istom satu, 3 istom primaocu, ništa u zadnjem satu
    private static AnomalyHistory Usual(int recent = 0, int sameHour = 10, int toRecipient = 3) =>
        new(30, 3000m, 30 * (20m * 20m + 100m * 100m), recent, sameHour, toRecipient);

    private static AnomalyResult Evaluate(decimal amount, AnomalyHistory history, decimal threshold = 0.55m)
    {
        var options = TestAnomalies.Options();
        options.Threshold = threshold;
        return TestAnomalies.Detector(options).Evaluate(new AnomalyInput(amount, history));
    }

    private static decimal[] Contributions(AnomalyResult r) =>
        [r.AmountContribution, r.FrequencyContribution, r.TimeContribution, r.RecipientContribution];

    [Fact]
    public void UsualTransaction_ScoresZero()
    {
        var result = Evaluate(100m, Usual());

        Assert.Equal([0m, 0m, 0m, 0m], Contributions(result));
        Assert.False(result.IsAnomaly);
    }

    // Iznos 3σ iznad prosjeka je pun signal: doprinos je težina iznosa (0,40), ostali ostaju 0
    [Fact]
    public void Amount_OnlyAmountChanges()
    {
        var usual = Evaluate(100m, Usual());
        var higher = Evaluate(160m, Usual());
        var half = Evaluate(130m, Usual());

        Assert.Equal([0.40m, 0m, 0m, 0m], Contributions(higher));
        Assert.Equal(0.20m, half.AmountContribution);
        Assert.True(higher.Score > usual.Score);
    }

    // Tri troška u zadnjem satu, a korisnik inače pravi najviše jedan dnevno: pun signal učestalosti
    [Fact]
    public void Frequency_OnlyFrequencyChanges()
    {
        var burst = Evaluate(100m, Usual(recent: 3));
        var one = Evaluate(100m, Usual(recent: 1));

        Assert.Equal([0m, 0.20m, 0m, 0m], Contributions(burst));
        Assert.Equal(Math.Round(0.20m / 3, 6), Math.Round(one.FrequencyContribution, 6));
    }

    // Sat u kojem korisnik nikad ne šalje: pun signal vremena. Udio ispod 5 % daje dio signala, a od 5 % ništa
    [Fact]
    public void Time_OnlyTimeChanges()
    {
        var never = Evaluate(100m, Usual(sameHour: 0));
        var rare = Evaluate(100m, Usual(sameHour: 1));
        var usual = Evaluate(100m, Usual(sameHour: 2));

        Assert.Equal([0m, 0m, 0.15m, 0m], Contributions(never));
        Assert.True(rare.TimeContribution is > 0m and < 0.15m);
        Assert.Equal(0m, usual.TimeContribution);
    }

    // Prvi put tom primaocu: pola signala, a cijeli kad je iznos iznad prosjeka
    [Fact]
    public void Recipient_OnlyRecipientChanges()
    {
        var newSmall = Evaluate(100m, Usual(toRecipient: 0));
        var newLarge = Evaluate(101m, Usual(toRecipient: 0));

        Assert.Equal([0m, 0m, 0m, 0.125m], Contributions(newSmall));
        Assert.Equal(0.25m, newLarge.RecipientContribution);
    }

    // Velik iznos noću novom primaocu: svi signali, skor iznad praga. Zbir doprinosa je skor
    [Fact]
    public void Combined_Signals_CrossThreshold()
    {
        var amountOnly = Evaluate(500m, Usual());
        var fraud = Evaluate(500m, Usual(sameHour: 0, toRecipient: 0));

        Assert.False(amountOnly.IsAnomaly);
        Assert.True(fraud.IsAnomaly);
        Assert.Equal(0.80m, fraud.Score);
        Assert.Equal(fraud.Score, Contributions(fraud).Sum());
    }

    // Skor tačno na pragu je anomalija, a ispod nije
    [Fact]
    public void Threshold_IsInclusive()
    {
        Assert.True(Evaluate(160m, Usual(), threshold: 0.40m).IsAnomaly);
        Assert.False(Evaluate(160m, Usual(), threshold: 0.41m).IsAnomaly);
    }

    // Manje od 5 troškova: samo apsolutni prag iznosa (1.000) i učestalost; vrijeme i primalac se ne računaju, pa ni
    // velik iznos novom primaocu noću sam ne prelazi prag
    [Fact]
    public void ColdStart_UsesOnlyAbsoluteAmountAndFrequency()
    {
        var history = new AnomalyHistory(3, 150m, 7500m, RecentCount: 0, SameHourCount: 0, ToRecipientCount: 0);

        var medium = Evaluate(500m, history);
        var large = Evaluate(5000m, history);
        var burst = Evaluate(5000m, history with { RecentCount = 3 });

        Assert.Equal([0.20m, 0m, 0m, 0m], Contributions(medium));
        Assert.Equal([0.40m, 0m, 0m, 0m], Contributions(large));
        Assert.False(large.IsAnomaly);
        Assert.True(burst.IsAnomaly);
    }

    // Istorija je jedan upit s agregatima: samo moji uspješni troškovi u valuti transakcije u 90 dana prije nje, bez nje same
    [Fact]
    public async Task LoadHistory_AggregatesOnlyMyPastSpending()
    {
        var context = await NewContextAsync();
        var me = await TestUsers.AddAsync(context, "ja", AppRoles.User);
        var friend = await TestUsers.AddAsync(context, "prijatelj", AppRoles.User);
        var stranger = await TestUsers.AddAsync(context, "drugi", AppRoles.User);
        var card = await TestCards.AddAsync(context, me, 5000m, last4: "1111");
        var second = await TestCards.AddAsync(context, me, 0m, last4: "2222");
        var friendCard = await TestCards.AddAsync(context, friend, 0m, last4: "3333");
        var strangerCard = await TestCards.AddAsync(context, stranger, 0m, last4: "4444");
        var now = new DateTime(2026, 6, 10, 14, 30, 0, DateTimeKind.Utc);

        await TestTransactions.AddAsync(context, card, friendCard, 100m, createdAt: now.AddDays(-10).AddHours(1));
        await TestTransactions.AddAsync(context, card, friendCard, 300m, createdAt: now.AddMinutes(-20));
        await TestTransactions.AddAsync(context, card, strangerCard, 200m, TransactionTypeCodes.StandingOrder,
            createdAt: now.AddDays(-30).AddHours(-6));
        await TestTransactions.AddAsync(context, card, friendCard, 999m, createdAt: now.AddDays(-91));
        await TestTransactions.AddAsync(context, card, second, 999m, TransactionTypeCodes.OwnCardTransfer, createdAt: now.AddDays(-1));
        await TestTransactions.AddAsync(context, card, friendCard, 999m, statusCode: TransactionStatusCodes.Failed,
            createdAt: now.AddDays(-1));
        await TestTransactions.AddAsync(context, strangerCard, friendCard, 999m, createdAt: now.AddDays(-1));
        var eurCard = await TestCards.AddAsync(context, me, 500m, currencyCode: CurrencyCodes.EUR, last4: "5555");
        var friendEur = await TestCards.AddAsync(context, friend, 0m, currencyCode: CurrencyCodes.EUR, last4: "6666");
        await TestTransactions.AddAsync(context, eurCard, friendEur, 999m, createdAt: now.AddDays(-2));
        var current = await TestTransactions.AddAsync(context, card, friendCard, 50m, createdAt: now);

        var history = await AnomalyDetector.LoadHistoryAsync(context, current, default);

        Assert.Equal(new AnomalyHistory(3, 600m, 100m * 100m + 300m * 300m + 200m * 200m, RecentCount: 1,
            SameHourCount: 2, ToRecipientCount: 2), history);
    }

    [Fact]
    public async Task LoadHistory_WithoutSpending_IsEmpty()
    {
        var context = await NewContextAsync();
        var me = await TestUsers.AddAsync(context, "ja", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "drugi", AppRoles.User);
        var current = await TestTransactions.AddAsync(context, await TestCards.AddAsync(context, me, 100m),
            await TestCards.AddAsync(context, other, 0m, last4: "9999"), 10m);

        Assert.Equal(AnomalyHistory.Empty, await AnomalyDetector.LoadHistoryAsync(context, current, default));
        Assert.True(AnomalyHistory.Empty.IsColdStart);
    }
}
