using Torvin.Model.Enums;

namespace Torvin.Services.StandingOrders;

// Termini trajnog naloga na jednom mjestu, za API (kreiranje, izmjena, nastavak) i Worker (sljedeći termin poslije
// izvršenja). Datum termina se računa po lokalnom kalendaru korisnika (Europe/Sarajevo), jer "svakog 31." i "svakog
// ponedjeljka" znače lokalni dan, a čuva se kao UTC trenutak. Vrijeme se prima kao parametar, pa je funkcija čista
public static class NextRunCalculator
{
    public static readonly TimeZoneInfo Zone = TimeZoneInfo.FindSystemTimeZoneById("Europe/Sarajevo");

    // Nalog se izvršava ujutro, prije uobičajenih plaćanja u toku dana. 08:00 nikad nije u rupi prelaza na ljetno
    // vrijeme (02:00–03:00), pa svaki dan ima tačno jedan takav trenutak
    public static readonly TimeOnly RunTime = new(8, 0);

    public static DateOnly LocalDate(DateTime utc) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Zone));

    public static DateTime ToRunUtc(DateOnly date) =>
        TimeZoneInfo.ConvertTimeToUtc(date.ToDateTime(RunTime, DateTimeKind.Unspecified), Zone);

    // Prvi termin koji nije prije fromDate (ni prije početka) i nije poslije kraja. Null znači da niz nema više termina
    public static DateOnly? OccurrenceOnOrAfter(StandingOrderFrequency frequency, DateOnly startDate, DateOnly? endDate,
        DateOnly fromDate)
    {
        var first = fromDate > startDate ? fromDate : startDate;
        DateOnly? date = frequency switch
        {
            StandingOrderFrequency.Once => fromDate <= startDate ? startDate : null,
            StandingOrderFrequency.Daily => first,
            StandingOrderFrequency.Weekly => startDate.AddDays((first.DayNumber - startDate.DayNumber + 6) / 7 * 7),
            StandingOrderFrequency.Monthly => MonthlyOnOrAfter(startDate, first),
            _ => throw new ArgumentOutOfRangeException(nameof(frequency), frequency, null),
        };

        return date is not null && (endDate is null || date <= endDate) ? date : null;
    }

    public static DateTime? NextRunUtc(StandingOrderFrequency frequency, DateOnly startDate, DateOnly? endDate,
        DateOnly fromDate) =>
        OccurrenceOnOrAfter(frequency, startDate, endDate, fromDate) is { } date ? ToRunUtc(date) : null;

    // Sljedeći termin poslije izvršenja: najranije sutra, i po datumu termina i po datumu izvršenja. Kad je Worker bio
    // ugašen, zakašnjeli termin se izvrši jednom, a propušteni se ne nadoknađuju, pa nema dvije uplate u danu. Do tog
    // termina se neuspio termin ponovo pokušava
    public static DateTime? NextRunAfterExecutionUtc(StandingOrderFrequency frequency, DateOnly startDate,
        DateOnly? endDate, DateTime termUtc, DateTime executedAtUtc)
    {
        var termDate = LocalDate(termUtc);
        var executionDate = LocalDate(executedAtUtc);
        return NextRunUtc(frequency, startDate, endDate,
            (termDate > executionDate ? termDate : executionDate).AddDays(1));
    }

    // Termin n je uvijek početak + n mjeseci, a ne prethodni termin + 1 mjesec. AddMonths dan 31. spusti na zadnji dan
    // kraćeg mjeseca (28./29. februar, 30. april), a sljedeći termin se opet računa od 31., pa se nalog vraća na 31.
    private static DateOnly MonthlyOnOrAfter(DateOnly startDate, DateOnly first)
    {
        var months = (first.Year - startDate.Year) * 12 + first.Month - startDate.Month;
        var candidate = startDate.AddMonths(months);
        return candidate >= first ? candidate : startDate.AddMonths(months + 1);
    }
}
