import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_desktop/features/dashboard/presentation/dashboard_format.dart';

void main() {
  test('promet je pun iznos do miliona, a od miliona skraćen', () {
    expect(DashboardFormat.turnover(999), '999,00');
    expect(DashboardFormat.turnover(57180), '57.180,00');
    expect(DashboardFormat.turnover(1284560.40), '1,28 mil.');
  });

  test('oznake Y ose su kratke', () {
    expect(DashboardFormat.axis(0), '0');
    expect(DashboardFormat.axis(750), '750');
    expect(DashboardFormat.axis(60000), '60k');
    expect(DashboardFormat.axis(2500), '2,5k');
    expect(DashboardFormat.axis(1200000), '1,2 mil.');
  });

  test('korak ose je okrugao broj koji u tri koraka pokrije najveći stupac', () {
    expect(DashboardFormat.axisStep(57180), 20000);
    expect(DashboardFormat.axisStep(6000), 2000);
    expect(DashboardFormat.axisStep(7000), 2500);
    expect(DashboardFormat.axisStep(120), 50);
    expect(DashboardFormat.axisStep(0), 1);
  });

  test('promjena u procentima ima predznak, a od nule je nema', () {
    expect(DashboardFormat.change(412, 380), '+8,4 %');
    expect(DashboardFormat.change(96.9, 100), '−3,1 %');
    expect(DashboardFormat.change(5, 5), '+0,0 %');
    expect(DashboardFormat.change(10, 0), isNull);
  });

  test('dan grafikona je kalendarski dan bez pomjeranja zone', () {
    final day = DateTime.parse('2026-04-06');
    expect(DashboardFormat.shortDay(day), '06.04.');
    expect(DashboardFormat.day(day), '06.04.2026');
  });

  test('zaglavlje ima dan u sedmici', () {
    expect(DashboardFormat.weekdayDate(DateTime(2026, 5, 5, 14, 30)), 'Utorak, 05.05.2026');
    expect(DashboardFormat.weekdayDate(DateTime(2026, 5, 10)), 'Nedjelja, 10.05.2026');
  });
}
