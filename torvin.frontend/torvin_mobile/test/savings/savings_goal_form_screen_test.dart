import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/amount_field.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api({List<Map<String, dynamic>>? activeCards}) => FakeApi({
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page(activeCards ?? [cardJson()])),
        'GET /currencies': (_) => json(200, page([
              {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka'},
              {'id': 2, 'code': 'EUR', 'name': 'Euro'},
            ])),
        'POST /savings-goals': (_) => json(201, savingsGoalJson(saved: 0, percent: 0)),
        'GET /savings-goals/3': (_) => json(200, savingsGoalJson()),
        'GET /savings-goals/3/movements': (_) => json(200, page([])),
        'PUT /savings-goals/3': (_) => json(200, savingsGoalJson()),
        'GET /savings-goals': (_) => json(200, page([])),
      });

  Future<void> enterAmount(WidgetTester tester, String text) => tester.enterText(
        find.descendant(of: find.byType(AmountCardField), matching: find.byType(TextField)),
        text,
      );

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('bez aktivne kartice forma se ne otvara, nego nudi dodavanje kartice', (tester) async {
    await pumpAt(tester, api(activeCards: []), '/savings/new');

    expect(find.text('Za štednju je potrebna kartica'), findsOneWidget);
    expect(find.text('Sačuvaj cilj'), findsNothing);
  });

  testWidgets('valute su samo one s mojih aktivnih kartica, a podrazumijevana je valuta glavne kartice', (tester) async {
    await pumpAt(tester, api(), '/savings/new');

    expect(find.text('BAM · Konvertibilna marka'), findsOneWidget);
    expect(find.textContaining('EUR'), findsNothing);
  });

  testWidgets('bez naziva i iznosa ništa se ne šalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/savings/new');

    await tapButton(tester, 'Sačuvaj cilj');

    expect(find.text('Naziv je obavezan.'), findsOneWidget);
    expect(find.text('Iznos je obavezan.'), findsOneWidget);
    expect(fake.sent('POST', '/savings-goals'), isEmpty);
  });

  testWidgets('izlaz s unesenim podacima pita', (tester) async {
    await pumpAt(tester, api(), '/savings/new');
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Naziv'), 'Auto');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);
  });

  testWidgets('novi cilj šalje naziv, iznos, valutu i rok bez roka, pa otvara detalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/savings/new');

    await tester.enterText(find.widgetWithText(TorvinTextField, 'Naziv'), '  Auto ');
    await enterAmount(tester, '2.000,00');
    await tapButton(tester, 'Sačuvaj cilj');

    final sent = fake.sent('POST', '/savings-goals');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'name': 'Auto', 'targetAmount': 2000, 'currencyId': 1, 'deadline': null});
    expect(find.text('Cilj „Auto” je napravljen.'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Novi cilj'), findsNothing);
    expect(find.text('62 % od 2.000,00 BAM'), findsOneWidget);
  });

  testWidgets('greška polja sa servera stoji ispod tog polja', (tester) async {
    final fake = api();
    fake.routes['POST /savings-goals'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'name': ['Već imate cilj s ovim nazivom.'],
          },
        });
    await pumpAt(tester, fake, '/savings/new');

    await tester.enterText(find.widgetWithText(TorvinTextField, 'Naziv'), 'Auto');
    await enterAmount(tester, '100,00');
    await tapButton(tester, 'Sačuvaj cilj');

    expect(
      find.descendant(
        of: find.widgetWithText(TorvinTextField, 'Naziv'),
        matching: find.text('Već imate cilj s ovim nazivom.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('izmjena: valuta samo za čitanje, popunjena polja i PUT bez valute', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/savings/3/edit');

    expect(find.widgetWithText(AppBar, 'Izmjena cilja'), findsOneWidget);
    expect(find.text('Valuta se ne mijenja, jer na cilju već može biti novca.'), findsOneWidget);
    expect(find.text('2.000,00'), findsOneWidget);

    await enterAmount(tester, '2.500,00');
    await tapButton(tester, 'Sačuvaj izmjene');

    final sent = fake.sent('PUT', '/savings-goals/3');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'name': 'Auto', 'targetAmount': 2500, 'deadline': null});
  });
}
