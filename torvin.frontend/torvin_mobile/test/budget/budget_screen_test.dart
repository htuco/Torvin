import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

void main() {
  final now = DateTime.now();
  final previous = DateTime(now.year, now.month - 1);

  FakeApi api(List<Map<String, dynamic>> budgets) => FakeApi({
        'GET /budgets': (_) => json(200, page(budgets)),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'GET /currencies': (_) => json(200, page([
              {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka'},
            ])),
      });

  testWidgets('tekući mjesec: kategorija, potrošeno, procenat od limita i stanje riječju', (tester) async {
    final fake = api([budgetJson(), budgetJson(id: 6, category: 'Zabava', spent: 600, percent: 120, state: 'Over')]);
    await pumpAt(tester, fake, '/budget');

    expect(find.text(DateFormatter.monthYear(now.year, now.month)), findsOneWidget);
    expect(fake.sent('GET', '/budgets').single.url.queryParameters['month'],
        DateFormatter.apiMonth(now.year, now.month));
    expect(find.text('Hrana'), findsOneWidget);
    expect(find.text('410,00'), findsOneWidget);
    expect(find.text('od 500,00 BAM'), findsWidgets);
    // Stanje je u kartici kategorije, a legenda objašnjava boje
    expect(find.text('Blizu limita', skipOffstage: false), findsOneWidget);
    expect(find.text('Preko limita', skipOffstage: false), findsOneWidget);
    expect(find.text('preko limita', skipOffstage: false), findsOneWidget);
    // Pregled: 1.010,00 od 1.000,00 je preko limita, uz preostale dane tekućeg mjeseca
    expect(find.text('101 %'), findsOneWidget);
    expect(find.text('Preko limita ovaj mjesec'), findsOneWidget);
    expect(find.textContaining('Potrošeno 1.010,00 od 1.000,00 BAM'), findsOneWidget);
  });

  testWidgets('strelica lijevo traži prethodni mjesec', (tester) async {
    final fake = api([budgetJson()]);
    await pumpAt(tester, fake, '/budget');

    await tester.tap(find.byTooltip('Prethodni mjesec'));
    await tester.pumpAndSettle();

    expect(find.text(DateFormatter.monthYear(previous.year, previous.month)), findsOneWidget);
    expect(fake.sent('GET', '/budgets').last.url.queryParameters['month'],
        DateFormatter.apiMonth(previous.year, previous.month));
  });

  testWidgets('prazan mjesec vodi na novi budžet za taj mjesec', (tester) async {
    await pumpAt(tester, api([]), '/budget');

    expect(find.text('Nema budžeta u ovom mjesecu'), findsOneWidget);
    await tester.tap(find.text('Novi budžet'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Novi budžet'), findsOneWidget);
    expect(find.text(DateFormatter.monthYear(now.year, now.month)), findsOneWidget);
  });
}
