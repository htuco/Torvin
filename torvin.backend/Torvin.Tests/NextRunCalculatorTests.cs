using Torvin.Model.Enums;
using Torvin.Services.StandingOrders;

namespace Torvin.Tests;

public class NextRunCalculatorTests
{
    private static DateOnly D(int year, int month, int day) => new(year, month, day);

    // Niz mjesečnog naloga od 31. januara: svaki sljedeći termin je dan poslije prethodnog
    private static List<DateOnly> MonthlySeries(DateOnly start, int count)
    {
        var dates = new List<DateOnly>();
        var from = start;
        for (var i = 0; i < count; i++)
        {
            var date = NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Monthly, start, null, from)!.Value;
            dates.Add(date);
            from = date.AddDays(1);
        }

        return dates;
    }

    [Fact]
    public void Monthly_On31st_GoesToLastDayOfShorterMonth_AndBackTo31st()
    {
        var series = MonthlySeries(D(2027, 1, 31), 5);

        Assert.Equal([D(2027, 1, 31), D(2027, 2, 28), D(2027, 3, 31), D(2027, 4, 30), D(2027, 5, 31)], series);
    }

    [Fact]
    public void Monthly_On31st_InLeapYear_GoesTo29thFebruary()
    {
        var series = MonthlySeries(D(2028, 1, 31), 3);

        Assert.Equal([D(2028, 1, 31), D(2028, 2, 29), D(2028, 3, 31)], series);
    }

    [Fact]
    public void Monthly_On30th_KeepsDay_ExceptFebruary()
    {
        var series = MonthlySeries(D(2027, 1, 30), 4);

        Assert.Equal([D(2027, 1, 30), D(2027, 2, 28), D(2027, 3, 30), D(2027, 4, 30)], series);
    }

    // Termin se računa od početka, pa i godinu dana kasnije nalog s 31. pada na 31.
    [Fact]
    public void Monthly_FromDateYearLater_UsesStartDay()
    {
        var date = NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Monthly, D(2027, 1, 31), null, D(2028, 3, 2));

        Assert.Equal(D(2028, 3, 31), date);
    }

    [Fact]
    public void Monthly_FromDateOnTerm_ReturnsThatTerm()
    {
        var date = NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Monthly, D(2027, 1, 31), null, D(2027, 2, 28));

        Assert.Equal(D(2027, 2, 28), date);
    }

    [Fact]
    public void Weekly_CrossesYearEnd()
    {
        var start = D(2026, 12, 21);

        Assert.Equal(D(2026, 12, 28),
            NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Weekly, start, null, D(2026, 12, 22)));
        Assert.Equal(D(2027, 1, 4),
            NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Weekly, start, null, D(2026, 12, 29)));
    }

    [Fact]
    public void Weekly_FromDateOnTerm_ReturnsThatTerm()
    {
        Assert.Equal(D(2027, 1, 4),
            NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Weekly, D(2026, 12, 21), null, D(2027, 1, 4)));
    }

    [Fact]
    public void Daily_ReturnsFromDate()
    {
        Assert.Equal(D(2027, 3, 1),
            NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Daily, D(2027, 2, 27), null, D(2027, 3, 1)));
    }

    [Fact]
    public void Once_HasOnlyStartDate()
    {
        var start = D(2027, 5, 10);

        Assert.Equal(start, NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Once, start, start, start));
        Assert.Null(NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Once, start, start, start.AddDays(1)));
    }

    [Theory]
    [InlineData(StandingOrderFrequency.Once)]
    [InlineData(StandingOrderFrequency.Daily)]
    [InlineData(StandingOrderFrequency.Weekly)]
    [InlineData(StandingOrderFrequency.Monthly)]
    public void FromDateBeforeStart_ReturnsStart(StandingOrderFrequency frequency)
    {
        var start = D(2027, 6, 15);

        Assert.Equal(start, NextRunCalculator.OccurrenceOnOrAfter(frequency, start, null, D(2027, 6, 1)));
    }

    [Fact]
    public void EndDate_StopsSeries()
    {
        var start = D(2027, 1, 31);
        var end = D(2027, 3, 30);

        Assert.Equal(D(2027, 2, 28), NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Monthly, start, end, D(2027, 2, 1)));
        Assert.Null(NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Monthly, start, end, D(2027, 3, 1)));
    }

    [Fact]
    public void EndDate_OnTerm_IncludesIt()
    {
        var start = D(2027, 1, 4);

        Assert.Equal(D(2027, 1, 18),
            NextRunCalculator.OccurrenceOnOrAfter(StandingOrderFrequency.Weekly, start, D(2027, 1, 18), D(2027, 1, 12)));
    }

    // 08:00 u Sarajevu je 07:00 UTC zimi (CET) i 06:00 UTC ljeti (CEST), i na dan prelaza
    [Theory]
    [InlineData(2027, 1, 15, 7)]
    [InlineData(2027, 7, 15, 6)]
    [InlineData(2027, 3, 27, 7)]
    [InlineData(2027, 3, 28, 6)]
    [InlineData(2027, 10, 30, 6)]
    [InlineData(2027, 10, 31, 7)]
    public void ToRunUtc_Is0800Local(int year, int month, int day, int utcHour)
    {
        var utc = NextRunCalculator.ToRunUtc(D(year, month, day));

        Assert.Equal(new DateTime(year, month, day, utcHour, 0, 0, DateTimeKind.Utc), utc);
        Assert.Equal(DateTimeKind.Utc, utc.Kind);
    }

    [Fact]
    public void NextRunUtc_IsTermAt0800Local_OrNullWhenNoTermsLeft()
    {
        var start = D(2027, 1, 31);

        Assert.Equal(new DateTime(2027, 2, 28, 7, 0, 0, DateTimeKind.Utc),
            NextRunCalculator.NextRunUtc(StandingOrderFrequency.Monthly, start, null, D(2027, 2, 1)));
        Assert.Null(NextRunCalculator.NextRunUtc(StandingOrderFrequency.Once, start, start, D(2027, 2, 1)));
    }

    // Kasno uveče po UTC-u je u Sarajevu već sljedeći dan
    [Fact]
    public void LocalDate_UsesSarajevoCalendar()
    {
        Assert.Equal(D(2027, 1, 1), NextRunCalculator.LocalDate(new DateTime(2026, 12, 31, 23, 30, 0, DateTimeKind.Utc)));
        Assert.Equal(D(2026, 12, 31), NextRunCalculator.LocalDate(new DateTime(2026, 12, 31, 22, 30, 0, DateTimeKind.Utc)));
    }

    private static DateTime Run(DateOnly date) => NextRunCalculator.ToRunUtc(date);

    // Izvršenje u terminu: sljedeći mjesečni termin s 31. ide na 28. februar, pa opet na 31.
    [Fact]
    public void NextRunAfterExecution_Monthly_On31st_GoesThroughFebruary()
    {
        var start = D(2027, 1, 31);

        var afterJanuary = NextRunCalculator.NextRunAfterExecutionUtc(StandingOrderFrequency.Monthly, start, null,
            Run(D(2027, 1, 31)), Run(D(2027, 1, 31)).AddMinutes(1));
        var afterFebruary = NextRunCalculator.NextRunAfterExecutionUtc(StandingOrderFrequency.Monthly, start, null,
            Run(D(2027, 2, 28)), Run(D(2027, 2, 28)).AddMinutes(1));

        Assert.Equal(Run(D(2027, 2, 28)), afterJanuary);
        Assert.Equal(Run(D(2027, 3, 31)), afterFebruary);
    }

    // Worker je bio ugašen tri dana: zakašnjeli termin se izvrši danas, a sljedeći je sutra, ne i današnji
    [Fact]
    public void NextRunAfterExecution_LateExecution_NextIsTomorrow()
    {
        var start = D(2027, 3, 1);

        var next = NextRunCalculator.NextRunAfterExecutionUtc(StandingOrderFrequency.Daily, start, null,
            Run(D(2027, 3, 1)), Run(D(2027, 3, 4)).AddHours(2));

        Assert.Equal(Run(D(2027, 3, 5)), next);
    }

    [Fact]
    public void NextRunAfterExecution_OnceOrLastTerm_IsNull()
    {
        var start = D(2027, 3, 1);
        var term = Run(start);

        Assert.Null(NextRunCalculator.NextRunAfterExecutionUtc(StandingOrderFrequency.Once, start, start, term, term));
        Assert.Null(NextRunCalculator.NextRunAfterExecutionUtc(StandingOrderFrequency.Weekly, start, D(2027, 3, 7),
            term, term));
    }
}
