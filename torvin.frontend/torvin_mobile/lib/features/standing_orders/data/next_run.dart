import 'package:torvin_core/torvin_core.dart';

/// Termini trajnog naloga po istom pravilu kao `NextRunCalculator.OccurrenceOnOrAfter` na backendu, da forma pokaže
/// "Sljedeće izvršenje" dok korisnik bira datum. Datumi su kalendarski dani bez vremena. Server poslije snimanja
/// vraća svoj termin, pa je ovo samo pregled.
abstract final class NextRun {
  /// Prvi termin koji nije prije [from] (ni prije početka) i nije poslije kraja. `null` znači da niz nema više termina.
  static DateTime? occurrenceOnOrAfter(StandingOrderFrequency frequency, DateTime start, DateTime? end, DateTime from) {
    final first = from.isAfter(start) ? from : start;
    final date = switch (frequency) {
      StandingOrderFrequency.once => from.isAfter(start) ? null : start,
      StandingOrderFrequency.daily => first,
      StandingOrderFrequency.weekly => _addDays(start, (_days(start, first) + 6) ~/ 7 * 7),
      StandingOrderFrequency.monthly => _monthlyOnOrAfter(start, first),
    };
    return date != null && (end == null || !date.isAfter(end)) ? date : null;
  }

  /// Termin n je uvijek početak + n mjeseci, a ne prethodni termin + 1 mjesec, pa se nalog s 31. vraća na 31.
  static DateTime _monthlyOnOrAfter(DateTime start, DateTime first) {
    final months = (first.year - start.year) * 12 + first.month - start.month;
    final candidate = _addMonths(start, months);
    return candidate.isBefore(first) ? _addMonths(start, months + 1) : candidate;
  }

  /// Kao `DateOnly.AddMonths`: dan koji kraći mjesec nema spušta se na njegov zadnji dan (31. → 30. april).
  static DateTime _addMonths(DateTime date, int months) {
    final month = DateTime.utc(date.year, date.month + months);
    final lastDay = DateTime.utc(month.year, month.month + 1, 0).day;
    return DateTime(month.year, month.month, date.day > lastDay ? lastDay : date.day);
  }

  // Dani se broje u UTC-u, jer lokalni dan pri prelazu na ljetno vrijeme nema 24 sata
  static int _days(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static DateTime _addDays(DateTime date, int days) => DateTime(date.year, date.month, date.day + days);
}
