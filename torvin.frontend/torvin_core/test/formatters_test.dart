import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  const minus = MoneyFormatter.minus;

  group('MoneyFormatter', () {
    test('tačka za hiljade, zarez za decimale i valuta iza iznosa', () {
      expect(MoneyFormatter.format(1245), '1.245,00 BAM');
      expect(MoneyFormatter.format(1234567.891), '1.234.567,89 BAM');
      expect(MoneyFormatter.format(0), '0,00 BAM');
      expect(MoneyFormatter.format(12.5, currency: 'EUR'), '12,50 EUR');
    });

    test('negativan iznos ima pravi minus, a uz predznak pozitivan ima plus', () {
      expect(MoneyFormatter.format(-120), '${minus}120,00 BAM');
      expect(MoneyFormatter.format(-1245.5, signed: true), '${minus}1.245,50 BAM');
      expect(MoneyFormatter.format(500, signed: true), '+500,00 BAM');
      expect(MoneyFormatter.format(0, signed: true), '0,00 BAM');
    });

    test('zaokružuje na pola dalje od nule, i kad double nije tačan', () {
      expect(MoneyFormatter.format(0.005), '0,01 BAM');
      expect(MoneyFormatter.format(-0.005), '${minus}0,01 BAM');
      expect(MoneyFormatter.format(2.675), '2,68 BAM');
      expect(MoneyFormatter.format(1.0049), '1,00 BAM');
    });

    test('iznos koji se zaokruži na nulu nema minus', () {
      expect(MoneyFormatter.format(-0.001), '0,00 BAM');
      expect(MoneyFormatter.format(-0.004, signed: true), '0,00 BAM');
    });
  });

  test('broj zapisa ima tačku za hiljade i nema decimala', () {
    expect(CountFormatter.format(0), '0');
    expect(CountFormatter.format(387), '387');
    expect(CountFormatter.format(3482), '3.482');
    expect(CountFormatter.format(184390), '184.390');
  });

  group('unos iznosa', () {
    test('naš oblik daje feninge', () {
      expect(MoneyFormatter.parseCents('1.245,00'), 124500);
      expect(MoneyFormatter.parseCents('1245'), 124500);
      expect(MoneyFormatter.parseCents('1.245'), 124500);
      expect(MoneyFormatter.parseCents('0,5'), 50);
      expect(MoneyFormatter.parseCents(' 12,05 '), 1205);
    });

    test('minus, treća decimala, tačka za decimale i slova nisu iznos', () {
      for (final text in ['12,345', '12.50', '-5', '1,2,3', '1.24,00', '0.500', 'abc', '']) {
        expect(MoneyFormatter.parseCents(text), isNull, reason: text);
      }
    });

    test('iznos za polje je bez valute i predznaka', () {
      expect(MoneyFormatter.amountText(1245), '1.245,00');
      expect(MoneyFormatter.amountText(50), '50,00');
      expect(MoneyFormatter.amountText(0.07), '0,07');
      expect(MoneyFormatter.centsText(124550), '1.245,50');
    });
  });

  group('DateFormatter', () {
    final local = DateTime(2026, 5, 5, 14, 22);

    test('datum, vrijeme i oboje kao u redu transakcije', () {
      expect(DateFormatter.date(local), '05.05.2026');
      expect(DateFormatter.time(local), '14:22');
      expect(DateFormatter.dateTime(local), '05.05.2026 · 14:22');
      expect(DateFormatter.dateTimeComma(local), '05.05.2026, 14:22');
    });

    test('UTC vrijeme s API-ja prikazuje se u lokalnoj zoni', () {
      final utc = local.toUtc();
      expect(DateFormatter.time(utc), '14:22');
      expect(DateFormatter.date(utc), '05.05.2026');
    });

    test('datum za API je kalendarski dan s nulama, bez vremena', () {
      expect(DateFormatter.apiDate(DateTime(2027, 3, 5, 23, 59)), '2027-03-05');
    });

    test('mjesec budžeta: naziv s godinom za ekran i GGGG-MM za API', () {
      expect(DateFormatter.monthYear(2026, 12), 'Decembar 2026');
      expect(DateFormatter.monthName(5), 'Maj');
      expect(DateFormatter.apiMonth(2026, 3), '2026-03');
    });

    test('rok važenja kartice je mjesec/godina', () {
      expect(DateFormatter.cardExpiry(DateTime(2028, 5, 31)), '05/28');
    });

    test('zaglavlje dana: danas, jučer (i preko granice mjeseca) ili datum', () {
      final now = DateTime(2026, 6, 1, 9, 0);
      expect(DateFormatter.dayHeader(DateTime(2026, 6, 1, 0, 5), now: now), 'Danas · 01.06.');
      expect(DateFormatter.dayHeader(DateTime(2026, 5, 31, 23, 50), now: now), 'Jučer · 31.05.');
      expect(DateFormatter.dayHeader(DateTime(2026, 5, 30, 12, 0), now: now), '30. maj');
      expect(DateFormatter.dayHeader(DateTime(2025, 12, 18, 12, 0), now: now), '18. decembar 2025');
    });

    test('red zadnjih transakcija: danas i jučer s vremenom, starije samo datum', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      expect(DateFormatter.recent(DateTime(2026, 6, 1, 0, 5), now: now), 'Danas, 00:05');
      expect(DateFormatter.recent(DateTime(2026, 5, 31, 23, 50), now: now), 'Jučer, 23:50');
      expect(DateFormatter.recent(DateTime(2026, 5, 30, 12, 0), now: now), '30.05.2026');
    });

    test('početak lokalnog dana za API je UTC trenutak lokalne ponoći, i za vrijeme u toku dana', () {
      final day = DateTime(2026, 5, 5, 18, 40);
      final start = DateTime.parse(DateFormatter.dayStartUtc(day));

      expect(start.isUtc, isTrue);
      expect(start, DateTime(2026, 5, 5).toUtc());
      expect(start.toLocal(), DateTime(2026, 5, 5));
    });
  });

  test('status transakcije: izvršena uspjeh, neuspjela greška, poništena neutralna', () {
    expect(TransactionAppearance.tone(TransactionStatusCodes.completed), StatusTone.success);
    expect(TransactionAppearance.tone(TransactionStatusCodes.failed), StatusTone.error);
    expect(TransactionAppearance.tone(TransactionStatusCodes.reversed), StatusTone.neutral);
    expect(TransactionAppearance.tone('Nepoznat'), StatusTone.neutral);
  });
}
