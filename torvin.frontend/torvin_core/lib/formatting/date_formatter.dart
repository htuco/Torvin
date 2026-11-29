import 'package:intl/intl.dart';

/// Datumi kao u dizajnu: `05.05.2026`, `14:22`, `05.05.2026 · 14:22`, `05.05.2026, 14:22`.
///
/// API vraća UTC, a korisnik čita svoje vrijeme, pa se sve formatira u lokalnoj zoni uređaja.
class DateFormatter {
  DateFormatter._();

  static final DateFormat _date = DateFormat('dd.MM.yyyy');
  static final DateFormat _time = DateFormat('HH:mm');
  static final DateFormat _cardExpiry = DateFormat('MM/yy');
  static final DateFormat _iso = DateFormat('yyyy-MM-dd');

  static String date(DateTime value) => _date.format(value.toLocal());

  static String time(DateTime value) => _time.format(value.toLocal());

  static String dateTime(DateTime value) => '${date(value)} · ${time(value)}';

  /// Datum i vrijeme u redu podataka detalja (1p): "04.05.2026, 09:15".
  static String dateTimeComma(DateTime value) => '${date(value)}, ${time(value)}';

  /// Zaglavlje dana u historiji: "Danas · 05.05.2026", "Jučer · 04.05.2026" ili samo datum. Dan je lokalni.
  /// `now` je za test, a inače je sada.
  static String dayHeader(DateTime value, {DateTime? now}) {
    final local = value.toLocal();
    final near = _nearDay(local, now ?? DateTime.now());
    return near == null ? date(local) : '$near · ${date(local)}';
  }

  /// Red zadnjih transakcija na Početnoj (1b): "Danas, 14:22", "Jučer, 09:15", a starije samo datum.
  static String recent(DateTime value, {DateTime? now}) {
    final local = value.toLocal();
    final near = _nearDay(local, now ?? DateTime.now());
    return near == null ? date(local) : '$near, ${time(local)}';
  }

  /// "Danas" ili "Jučer" kad je lokalni dan vrijednosti danas ili jučer, inače `null`.
  static String? _nearDay(DateTime local, DateTime clock) {
    final day = DateTime(local.year, local.month, local.day);
    // DateTime sam preračuna dan 0 u zadnji dan prethodnog mjeseca
    if (day == DateTime(clock.year, clock.month, clock.day)) {
      return 'Danas';
    }
    if (day == DateTime(clock.year, clock.month, clock.day - 1)) {
      return 'Jučer';
    }
    return null;
  }

  /// Kalendarski datum za API (`2026-05-05`). Izbor datuma daje lokalnu ponoć, pa se zona ne mijenja.
  static String isoDate(DateTime value) => _iso.format(value);

  /// Rok važenja kartice (`05/28`). To je kalendarski datum bez vremena, pa se zona ne mijenja.
  static String cardExpiry(DateTime value) => _cardExpiry.format(value);
}
