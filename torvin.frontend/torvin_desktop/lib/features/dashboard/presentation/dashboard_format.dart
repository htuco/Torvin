import 'dart:math' as math;

import 'package:torvin_core/torvin_core.dart';

/// Formati koje ima samo dashboard admina (2a): dan u sedmici u zaglavlju, skraćen promet, oznake osa grafikona i
/// promjena u procentima.
abstract final class DashboardFormat {
  static const List<String> _weekdays = ['Ponedjeljak', 'Utorak', 'Srijeda', 'Četvrtak', 'Petak', 'Subota', 'Nedjelja'];

  /// Zaglavlje: "Utorak, 05.05.2026". Dan je lokalni.
  static String weekdayDate(DateTime value) {
    final local = value.toLocal();
    return '${_weekdays[local.weekday - 1]}, ${DateFormatter.date(local)}';
  }

  /// Kalendarski dan grafikona bez godine ("06.04."). Dan s backenda je `DateOnly`, pa se zona ne mijenja.
  static String shortDay(DateTime day) => '${_two(day.day)}.${_two(day.month)}.';

  /// Kalendarski dan u tooltipu grafikona ("22.04.2026"), bez promjene zone.
  static String day(DateTime day) => '${shortDay(day)}${day.year}';

  /// Promet u KPI kartici: do milion pun iznos ("57.180,00"), a od miliona skraćeno ("1,28 mil."). Valuta ide
  /// odvojeno, manjim slovima.
  static String turnover(double amount) {
    if (amount.abs() < 1000000) {
      return MoneyFormatter.amountText(amount);
    }
    return '${_decimal(amount / 1000000, 2)} mil.';
  }

  /// Oznaka Y ose: "0", "750", "60k", "1,2 mil.".
  static String axis(double value) {
    if (value.abs() >= 1000000) {
      return '${_trimmed(value / 1000000)} mil.';
    }
    if (value.abs() >= 1000) {
      return '${_trimmed(value / 1000)}k';
    }
    return _trimmed(value);
  }

  /// Korak Y ose za tri podjele iznad nule: "okrugao" broj (1, 2, 2,5 ili 5 puta stepen desetke) takav da tri
  /// koraka pokriju najveći stupac. Bez prometa je korak 1, da osa ipak ima oznake.
  static double axisStep(double maxValue) {
    if (maxValue <= 0) {
      return 1;
    }
    final raw = maxValue / 3;
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final factor in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
      if (factor * magnitude >= raw) {
        return factor * magnitude;
      }
    }
    return 10 * magnitude;
  }

  /// Promjena u odnosu na prethodnu vrijednost s predznakom: "+8,4 %", "−3,1 %". `null` kad prethodne vrijednosti
  /// nema (0), jer se procenat od nule ne može izračunati.
  static String? change(double current, double previous) {
    if (previous == 0) {
      return null;
    }
    final percent = (current - previous) / previous * 100;
    final sign = percent < 0 ? MoneyFormatter.minus : '+';
    return '$sign${_decimal(percent.abs(), 1)} %';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _decimal(double value, int digits) => value.toStringAsFixed(digits).replaceAll('.', ',');

  /// Cijeli broj bez decimala, a inače jedna decimala ("60", "1,5").
  static String _trimmed(double value) =>
      value == value.roundToDouble() ? value.round().toString() : _decimal(value, 1);
}
