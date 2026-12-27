import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/amount_field.dart';

import '../support/fake_api.dart';
import 'money_request_details_screen_test.dart' show moneyRequestJson;

void main() {
  FakeApi api({List<Map<String, dynamic>>? activeCards, int createStatus = 201, Object? createBody}) => FakeApi({
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page(activeCards ?? [cardJson()])),
        'GET /currencies': (_) => json(200, page([
              {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka'},
              {'id': 2, 'code': 'EUR', 'name': 'Euro'},
            ])),
        'GET /favorite-recipients': (_) => json(200, page([])),
        'GET /recipients/search': (_) => json(200, page([recipientJson()])),
        'POST /money-requests': (_) => json(createStatus, createBody ?? moneyRequestJson(direction: 'Sent')),
        'GET /money-requests/4': (_) => json(200, moneyRequestJson(direction: 'Sent')),
      });

  Future<void> chooseMarko(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Primalac'), 'mar');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Pošalji zahtjev'));
    await tester.tap(find.text('Pošalji zahtjev'));
    await tester.pumpAndSettle();
  }

  testWidgets('bez aktivne kartice forma se ne otvara, nego nudi dodavanje kartice', (tester) async {
    await pumpAt(tester, api(activeCards: []), '/money-requests/new');

    expect(find.text('Za zahtjev je potrebna kartica'), findsOneWidget);
    expect(find.text('Pošalji zahtjev'), findsNothing);
  });

  testWidgets('valuta se bira samo među valutama mojih aktivnih kartica', (tester) async {
    await pumpAt(tester, api(), '/money-requests/new');

    expect(find.text('BAM · Konvertibilna marka'), findsOneWidget);
    await tester.tap(find.text('BAM · Konvertibilna marka'));
    await tester.pumpAndSettle();
    expect(find.text('EUR · Euro'), findsNothing);
  });

  testWidgets('ispravan zahtjev šalje iznos, valutu i poruku, pa otvara detalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/money-requests/new');

    await chooseMarko(tester);
    await tester.enterText(
      find.descendant(of: find.byType(AmountCardField), matching: find.byType(TextField)),
      '30,00',
    );
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Poruka (opciono)'), 'Karte za kino');
    await send(tester);

    final sent = fake.sent('POST', '/money-requests');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'payerUserId': 5, 'amount': 30, 'currencyId': 1, 'note': 'Karte za kino'});
    expect(find.text('Zahtjev za 30,00 BAM je poslan.'), findsOneWidget);
    expect(find.text('Otkaži zahtjev'), findsOneWidget);
  });

  testWidgets('bez primaoca i iznosa ništa se ne šalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/money-requests/new');

    await send(tester);
    expect(find.text('Iznos je obavezan.'), findsOneWidget);
    expect(find.text('Izaberite primaoca iz rezultata, omiljenih ili QR koda.'), findsOneWidget);
    expect(fake.sent('POST', '/money-requests'), isEmpty);
  });

  testWidgets('poruka servera bez polja stoji ispod forme', (tester) async {
    await pumpAt(
      tester,
      api(createStatus: 400, createBody: {'message': 'Već imate otvoren zahtjev prema ovom korisniku.'}),
      '/money-requests/new',
    );

    await chooseMarko(tester);
    await tester.enterText(
      find.descendant(of: find.byType(AmountCardField), matching: find.byType(TextField)),
      '30',
    );
    await send(tester);
    expect(find.text('Već imate otvoren zahtjev prema ovom korisniku.'), findsOneWidget);
  });
}
