import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/shell/torvin_dock.dart';
import 'package:torvin_mobile/app/widgets/amount_field.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api({List<Map<String, dynamic>>? activeCards, Duration delay = Duration.zero}) => FakeApi(delay: delay, {
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page(activeCards ?? [cardJson()])),
        'GET /currencies': (_) => json(200, page([
              {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka'},
              {'id': 2, 'code': 'EUR', 'name': 'Euro'},
            ])),
        'POST /budgets': (_) => json(201, budgetJson(spent: 0, percent: 0, state: 'Ok')),
        'GET /budgets/5': (_) => json(200, budgetJson()),
        'PUT /budgets/5': (_) => json(200, budgetJson()),
        'DELETE /budgets/5': (_) => http.Response('', 204),
        'GET /budgets': (_) => json(200, page([])),
      });

  Future<void> enterLimit(WidgetTester tester, String text) async {
    await tester.enterText(find.descendant(of: find.byType(AmountCardField), matching: find.byType(TextField)), text);
    await tester.pump();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> chooseCategory(WidgetTester tester, String name) async {
    await tester.tap(find.text('Izaberite kategoriju'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  Future<void> openNew(WidgetTester tester) async {
    await tester.tap(find.text('Novi budžet').last);
    await tester.pumpAndSettle();
    expect(find.text('Sačuvaj budžet'), findsOneWidget);
  }

  testWidgets('bez aktivne kartice forma se ne otvara, nego nudi dodavanje kartice', (tester) async {
    await pumpAt(tester, api(activeCards: []), '/budget/new?month=2026-03');

    expect(find.text('Za budžet je potrebna kartica'), findsOneWidget);
    expect(find.text('Sačuvaj budžet'), findsNothing);
  });

  testWidgets('bez kategorija u šifarniku forma se ne otvara, nego kaže zašto', (tester) async {
    final fake = api();
    fake.routes['GET /transaction-categories'] = (_) => json(200, page([]));
    await pumpAt(tester, fake, '/budget/new?month=2026-03');

    expect(find.text('Nema kategorija'), findsOneWidget);
    expect(find.text('Sačuvaj budžet'), findsNothing);
  });

  testWidgets('bez kategorije i limita ništa se ne šalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/budget/new?month=2026-03');

    await tapButton(tester, 'Sačuvaj budžet');

    expect(find.text('Kategorija je obavezna.'), findsOneWidget);
    expect(find.text('Iznos je obavezan.'), findsOneWidget);
    expect(fake.sent('POST', '/budgets'), isEmpty);
  });

  testWidgets('izlaz s unesenim podacima pita, a prazna forma ne pita', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/budget');
    await openNew(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Sačuvaj budžet'), findsNothing);

    await openNew(tester);
    await enterLimit(tester, '200');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(find.text('200'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odbaci'));
    await tester.pumpAndSettle();
    expect(find.text('Sačuvaj budžet'), findsNothing);
    expect(fake.sent('POST', '/budgets'), isEmpty);
  });

  testWidgets('ponovni dodir na aktivan tab pita, kao i Nazad', (tester) async {
    await pumpAt(tester, api(), '/budget/new?month=2026-03');
    await enterLimit(tester, '200');

    await tester.tap(find.descendant(of: find.byType(TorvinDock), matching: find.text('Početna')));
    await tester.pumpAndSettle();
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(find.text('200'), findsOneWidget);
  });

  testWidgets('Nazad dok se budžet briše ne pita i ne prekida brisanje', (tester) async {
    const delay = Duration(seconds: 1);
    final fake = api(delay: delay);
    await pumpAt(tester, fake, '/budget/5/edit');
    await tester.pumpAndSettle(delay);
    await enterLimit(tester, '200');
    await tapButton(tester, 'Obriši budžet');
    await tester.tap(find.descendant(of: find.byType(TorvinDialog), matching: find.text('Obriši budžet')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Odbaciti izmjene?'), findsNothing);

    await tester.pumpAndSettle(delay);
    expect(fake.sent('DELETE', '/budgets/5'), hasLength(1));
    expect(find.text('Izmjena budžeta'), findsNothing);
  });

  testWidgets('novi budžet šalje kategoriju, valutu, mjesec iz liste i limit, pa se vraća', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/budget/new?month=2026-03');

    expect(find.text('Mart 2026'), findsOneWidget);
    expect(find.text('BAM · Konvertibilna marka'), findsOneWidget);
    expect(find.textContaining('EUR'), findsNothing);
    await chooseCategory(tester, 'Hrana');
    await enterLimit(tester, '500,00');
    await tapButton(tester, 'Sačuvaj budžet');

    final sent = fake.sent('POST', '/budgets');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body),
        {'transactionCategoryId': 1, 'currencyId': 1, 'year': 2026, 'month': 3, 'limitAmount': 500});
    expect(find.text('Budžet „Hrana” je postavljen.'), findsOneWidget);
  });

  testWidgets('budžet koji postoji: greška servera stoji ispod kategorije', (tester) async {
    final fake = api();
    fake.routes['POST /budgets'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'transactionCategoryId': ['Budžet za tu kategoriju u tom mjesecu već postoji.'],
          },
        });
    await pumpAt(tester, fake, '/budget/new?month=2026-03');

    await chooseCategory(tester, 'Hrana');
    await enterLimit(tester, '500,00');
    await tapButton(tester, 'Sačuvaj budžet');

    expect(
      find.descendant(
        of: find.widgetWithText(TorvinDropdownField<int>, 'Kategorija'),
        matching: find.text('Budžet za tu kategoriju u tom mjesecu već postoji.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('greška mjeseca sa servera stoji ispod polja Mjesec', (tester) async {
    final fake = api();
    fake.routes['POST /budgets'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'year': ['Godina mora biti između 2000 i 2100.'],
          },
        });
    await pumpAt(tester, fake, '/budget/new?month=1999-01');

    await chooseCategory(tester, 'Hrana');
    await enterLimit(tester, '500,00');
    await tapButton(tester, 'Sačuvaj budžet');

    expect(
      find.descendant(
        of: find.widgetWithText(TorvinTextField, 'Mjesec'),
        matching: find.text('Godina mora biti između 2000 i 2100.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('izmjena: kategorija, valuta i mjesec samo za čitanje, a PUT nosi samo limit', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/budget/5/edit');

    expect(find.widgetWithText(AppBar, 'Izmjena budžeta'), findsOneWidget);
    expect(find.text('500,00'), findsOneWidget);
    expect(find.text('Za drugu kategoriju, valutu ili mjesec napravite novi budžet.'), findsOneWidget);

    await enterLimit(tester, '600,00');
    await tapButton(tester, 'Sačuvaj izmjene');

    expect(jsonDecode(fake.sent('PUT', '/budgets/5').single.body), {'limitAmount': 600});
    expect(find.text('Budžet „Hrana” je izmijenjen.'), findsOneWidget);
  });

  testWidgets('brisanje traži potvrdu, a obrisan budžet se ne traži ponovo', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/budget');
    fake.routes['GET /budgets'] = (_) => json(200, page([budgetJson()]));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sljedeći mjesec'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hrana'));
    await tester.pumpAndSettle();

    await tapButton(tester, 'Obriši budžet');
    expect(find.text('Obrisati budžet „Hrana”?'), findsOneWidget);
    final loads = fake.sent('GET', '/budgets/5').length;
    await tester.tap(find.descendant(of: find.byType(TorvinDialog), matching: find.text('Obriši budžet')));
    await tester.pumpAndSettle();

    expect(fake.sent('DELETE', '/budgets/5'), hasLength(1));
    expect(fake.sent('GET', '/budgets/5'), hasLength(loads));
    expect(find.text('Budžet „Hrana” je obrisan.'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Budžet'), findsOneWidget);
  });
}
