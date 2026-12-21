import 'package:flutter/material.dart';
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
    expect(fake.sent('GET', '/savings-goals').single.url.queryParameters['achieved'], 'false');
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('1.240,00 BAM'), findsOneWidget);
    expect(find.text('62 % od 2.000,00 BAM · Još 21 dan, do 01.06.2027'), findsOneWidget);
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
}
