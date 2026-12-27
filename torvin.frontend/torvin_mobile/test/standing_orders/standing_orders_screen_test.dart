import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';
import 'standing_order_details_screen_test.dart' show standingOrderJson;

void main() {
  testWidgets('red naloga: primalac, učestalost, sljedeće izvršenje, status i iznos', (tester) async {
    await pumpAt(
      tester,
      FakeApi({
        'GET /standing-orders': (_) => json(200, page([
              standingOrderJson(),
              standingOrderJson(id: 10, status: 'Paused', frequency: 'Weekly', nextExecutionAt: null),
            ])),
      }),
      '/standing-orders',
    );

    expect(find.widgetWithText(AppBar, 'Trajni nalozi'), findsOneWidget);
    expect(find.text('Marko Petrović'), findsNWidgets(2));
    final next = DateFormatter.date(DateTime.parse('2027-01-01T07:00:00Z'));
    expect(find.text('Mjesečno · Sljedeće $next'), findsOneWidget);
    // Pauziran nalog nema sljedeće izvršenje
    expect(find.text('Sedmično'), findsOneWidget);
    expect(find.text('Aktivan'), findsWidgets);
    expect(find.text('Pauziran'), findsWidgets);
    expect(find.text('350,00 BAM'), findsNWidgets(2));
  });

  testWidgets('filter statusa šalje status, a prazan rezultat nudi uklanjanje filtera', (tester) async {
    final fake = FakeApi({
      'GET /standing-orders': (request) => json(
            200,
            page(request.url.queryParameters['status'] == 'Paused' ? [] : [standingOrderJson()]),
          ),
    });
    await pumpAt(tester, fake, '/standing-orders');

    await tester.tap(find.text('Pauzirani'));
    await tester.pumpAndSettle();

    expect(fake.sent('GET', '/standing-orders').last.url.queryParameters['status'], 'Paused');
    expect(find.text('Nema naloga sa statusom „Pauziran”.'), findsOneWidget);

    await tester.tap(find.text('Ukloni filter'));
    await tester.pumpAndSettle();
    expect(find.text('Marko Petrović'), findsOneWidget);
  });

  testWidgets('bez naloga prazno stanje vodi na novi nalog', (tester) async {
    await pumpAt(
      tester,
      FakeApi({
        'GET /standing-orders': (_) => json(200, page([])),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'GET /favorite-recipients': (_) => json(200, page([])),
      }),
      '/standing-orders',
    );

    expect(find.text('Nema trajnih naloga'), findsOneWidget);
    await tester.tap(find.text('Novi nalog'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Novi nalog'), findsOneWidget);
  });

  testWidgets('greška liste je poruka servera s ponovnim pokušajem', (tester) async {
    await pumpAt(
      tester,
      FakeApi({'GET /standing-orders': (_) => json(500, {'message': 'Servis trenutno nije dostupan.'})}),
      '/standing-orders',
    );

    expect(find.text('Nalozi se nisu učitali'), findsOneWidget);
    expect(find.text('Servis trenutno nije dostupan.'), findsOneWidget);
  });
}
