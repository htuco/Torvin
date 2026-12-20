import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_mobile/features/standing_orders/data/next_run.dart';
import 'package:torvin_mobile/features/standing_orders/data/standing_order_response.dart';

// Isti slučajevi kao `NextRunCalculatorTests` na backendu, da pregled u formi računa isto što i server
void main() {
  DateTime d(int year, int month, int day) => DateTime(year, month, day);

  List<DateTime> monthlySeries(DateTime start, int count) {
    final dates = <DateTime>[];
    var from = start;
    for (var i = 0; i < count; i++) {
      final date = NextRun.occurrenceOnOrAfter(StandingOrderFrequency.monthly, start, null, from)!;
      dates.add(date);
      from = DateTime(date.year, date.month, date.day + 1);
    }
    return dates;
  }

  test('mjesečni s 31. ide na zadnji dan kraćeg mjeseca i vraća se na 31.', () {
    expect(monthlySeries(d(2027, 1, 31), 5), [
      d(2027, 1, 31),
      d(2027, 2, 28),
      d(2027, 3, 31),
      d(2027, 4, 30),
      d(2027, 5, 31),
    ]);
  });

  test('mjesečni s 31. u prestupnoj godini ide na 29. februar', () {
    expect(monthlySeries(d(2028, 1, 31), 3), [d(2028, 1, 31), d(2028, 2, 29), d(2028, 3, 31)]);
  });

  test('mjesečni s 30. zadržava dan osim u februaru', () {
    expect(monthlySeries(d(2027, 1, 30), 4), [d(2027, 1, 30), d(2027, 2, 28), d(2027, 3, 30), d(2027, 4, 30)]);
  });

  test('mjesečni godinu dana kasnije pada na dan početka', () {
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.monthly, d(2027, 1, 31), null, d(2028, 3, 2)),
        d(2028, 3, 31));
  });

  test('mjesečni od dana termina vraća taj termin', () {
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.monthly, d(2027, 1, 31), null, d(2027, 2, 28)),
        d(2027, 2, 28));
  });

  test('sedmični prelazi kraj godine i vraća termin kad je from na terminu', () {
    final start = d(2026, 12, 21);
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.weekly, start, null, d(2026, 12, 22)), d(2026, 12, 28));
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.weekly, start, null, d(2026, 12, 29)), d(2027, 1, 4));
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.weekly, start, null, d(2027, 1, 4)), d(2027, 1, 4));
  });

  test('sedmični preko prelaza na ljetno vrijeme ostaje na istom danu u sedmici', () {
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.weekly, d(2027, 3, 22), null, d(2027, 3, 30)),
        d(2027, 4, 5));
  });

  test('dnevni vraća from', () {
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.daily, d(2027, 2, 27), null, d(2027, 3, 1)), d(2027, 3, 1));
  });

  test('jednokratni ima samo datum početka', () {
    final start = d(2027, 5, 10);
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.once, start, start, start), start);
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.once, start, start, d(2027, 5, 11)), isNull);
  });

  for (final frequency in StandingOrderFrequency.values) {
    test('${frequency.apiName}: from prije početka vraća početak', () {
      final start = d(2027, 6, 15);
      expect(NextRun.occurrenceOnOrAfter(frequency, start, null, d(2027, 6, 1)), start);
    });
  }

  test('kraj zaustavlja niz, a termin na dan kraja je uključen', () {
    final start = d(2027, 1, 31);
    final end = d(2027, 3, 30);
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.monthly, start, end, d(2027, 2, 1)), d(2027, 2, 28));
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.monthly, start, end, d(2027, 3, 1)), isNull);
    expect(NextRun.occurrenceOnOrAfter(StandingOrderFrequency.weekly, d(2027, 1, 4), d(2027, 1, 18), d(2027, 1, 12)),
        d(2027, 1, 18));
  });
}
