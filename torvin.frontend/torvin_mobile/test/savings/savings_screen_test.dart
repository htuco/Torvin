import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';

void main() {
  testWidgets('aktivni ciljevi su podrazumijevani: naziv, ušteđeno, procenat od cilja i rok', (tester) async {
    final fake = FakeApi({
      'GET /savings-goals': (_) => json(200, page([
            savingsGoalJson(deadline: '2027-06-01', daysLeft: 21),
          ])),
    });
    await pumpAt(tester, fake, '/savings');

    expect(find.widgetWithText(AppBar, 'Štednja'), findsOneWidget);
    // Lista traži aktivne, a sažetak sve ciljeve jednom stranicom od 100
    final requests = fake.sent('GET', '/savings-goals').map((r) => r.url.queryParameters).toList();
    expect(requests.where((q) => q['pageSize'] == '20').single['achieved'], 'false');
    expect(requests.where((q) => q['pageSize'] == '100').single.containsKey('achieved'), isFalse);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Ukupno ušteđeno'), findsOneWidget);
    expect(find.textContaining('/ 2.000,00 BAM'), findsOneWidget);
    expect(find.text('62 %'), findsOneWidget);
    expect(find.text('Još 21 dan, do 01.06.2027'), findsOneWidget);
    expect(find.text('Uplati'), findsOneWidget);
  });

  testWidgets('dostignuti cilj ima oznaku, a prazan filter nudi aktivne', (tester) async {
    final fake = FakeApi({
      'GET /savings-goals': (request) => json(
            200,
            page(request.url.queryParameters['achieved'] == 'true'
                ? []
                : [savingsGoalJson(saved: 2000, percent: 100, achievedAt: '2026-12-01T10:00:00Z')]),
          ),
    });
    await pumpAt(tester, fake, '/savings');
    expect(find.text('Dostignut'), findsOneWidget);

    await tester.tap(find.text('Dostignuti'));
    await tester.pumpAndSettle();
    expect(find.text('Nema dostignutih ciljeva'), findsOneWidget);

    await tester.tap(find.text('Prikaži aktivne'));
    await tester.pumpAndSettle();
    expect(find.text('Auto'), findsOneWidget);
  });

  testWidgets('bez ciljeva prazno stanje vodi na novi cilj', (tester) async {
    await pumpAt(
      tester,
      FakeApi({
        'GET /savings-goals': (_) => json(200, page([])),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'GET /currencies': (_) => json(200, page([
              {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka'},
            ])),
      }),
      '/savings',
    );

    expect(find.text('Nema ciljeva štednje'), findsOneWidget);
    await tester.tap(find.text('Novi cilj'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Novi cilj'), findsOneWidget);
  });

  testWidgets('"Uplati" s liste otvara dijalog uplate i kad se kartice tek učitavaju', (tester) async {
    final fake = FakeApi({
      'GET /savings-goals': (_) => json(200, page([savingsGoalJson()])),
      'GET /cards': (_) => json(200, page([cardJson()])),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
    }, delay: const Duration(milliseconds: 200));
    await pumpAt(tester, fake, '/savings', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tap(find.text('Uplati'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Uplata na cilj'), findsOneWidget);
  });
}
