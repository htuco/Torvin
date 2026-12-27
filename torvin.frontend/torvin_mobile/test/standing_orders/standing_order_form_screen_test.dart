import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/amount_field.dart';

import '../support/fake_api.dart';
import 'standing_order_details_screen_test.dart' show executionJson, standingOrderJson;

void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final todayText = DateFormatter.date(today);

  FakeApi api({
    List<Map<String, dynamic>>? activeCards,
    Map<String, dynamic>? order,
    List<Map<String, dynamic>> executions = const [],
  }) =>
      FakeApi({
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page(activeCards ?? [cardJson()])),
        'GET /favorite-recipients': (_) => json(200, page([])),
        'GET /recipients/search': (_) => json(200, page([recipientJson()])),
        'POST /standing-orders': (_) => json(201, standingOrderJson()),
        'GET /standing-orders/9': (_) => json(200, order ?? standingOrderJson()),
        'GET /standing-orders/9/executions': (_) => json(200, page(executions)),
        'PUT /standing-orders/9': (_) => json(200, order ?? standingOrderJson()),
      });

  Future<void> chooseMarko(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Primalac'), 'mar');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
  }

  Future<void> enterAmount(WidgetTester tester, String text) => tester.enterText(
        find.descendant(of: find.byType(AmountCardField), matching: find.byType(TextField)),
        text,
      );

  Future<void> chooseFrequency(WidgetTester tester, String from, String to) async {
    await tester.tap(find.text(from));
    await tester.pumpAndSettle();
    await tester.tap(find.text(to).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final form = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
    // Forma je duža od ekrana: prvo se dugme izgradi, pa dovede iznad donje trake
    await tester.scrollUntilVisible(find.text(label), 200, scrollable: form);
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('bez aktivne kartice forma se ne otvara, nego nudi dodavanje kartice', (tester) async {
    await pumpAt(tester, api(activeCards: []), '/standing-orders/new');

    expect(find.text('Za nalog je potrebna kartica'), findsOneWidget);
    expect(find.text('Zakaži nalog'), findsNothing);
  });

  testWidgets('početak je danas, a sljedeće izvršenje se prikazuje uživo', (tester) async {
    await pumpAt(tester, api(), '/standing-orders/new');

    expect(find.text('Mjesečno'), findsOneWidget);
    expect(find.widgetWithText(DateField, 'Datum početka'), findsOneWidget);
    expect(find.text(todayText), findsOneWidget);
    expect(find.text('Sljedeće izvršenje: $todayText'), findsOneWidget);
    expect(find.widgetWithText(DateField, 'Datum kraja (opciono)'), findsOneWidget);
  });

  testWidgets('jednokratni nalog nema datum kraja', (tester) async {
    await pumpAt(tester, api(), '/standing-orders/new');

    await chooseFrequency(tester, 'Mjesečno', 'Jednokratno');

    expect(find.widgetWithText(DateField, 'Datum'), findsOneWidget);
    expect(find.textContaining('Datum kraja'), findsNothing);
    expect(find.text('Sljedeće izvršenje: $todayText'), findsOneWidget);
  });

  testWidgets('bez primaoca i iznosa ništa se ne šalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/standing-orders/new');

    await tapButton(tester, 'Zakaži nalog');

    expect(find.text('Iznos je obavezan.'), findsOneWidget);
    expect(find.text('Izaberite primaoca iz rezultata, omiljenih ili QR koda.'), findsOneWidget);
    expect(fake.sent('POST', '/standing-orders'), isEmpty);
  });

  testWidgets('izlaz s unesenim podacima pita', (tester) async {
    await pumpAt(tester, api(), '/standing-orders/new');
    await enterAmount(tester, '50');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);
  });

  testWidgets('ispravan nalog šalje karticu, iznos, učestalost i datume, pa otvara detalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/standing-orders/new');

    await chooseMarko(tester);
    await enterAmount(tester, '350,00');
    await chooseFrequency(tester, 'Mjesečno', 'Sedmično');
    // Kraj se bira kalendarom: potvrda bez dodira dana uzima prvi dozvoljeni dan (početak)
    await tester.tap(find.widgetWithText(DateField, 'Datum kraja (opciono)'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.byType(TextButton)).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Napomena (opciono)'), 'Kirija');
    await tapButton(tester, 'Zakaži nalog');

    final sent = fake.sent('POST', '/standing-orders');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {
      'recipientUserId': 5,
      'sourceCardId': 7,
      'amount': 350,
      'frequency': 'Weekly',
      'startDate': DateFormatter.apiDate(today),
      'endDate': DateFormatter.apiDate(today),
      'note': 'Kirija',
    });
    expect(find.text('Nalog za 350,00 BAM je zakazan.'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Trajni nalog'), findsOneWidget);
  });

  testWidgets('greška polja sa servera stoji ispod tog polja', (tester) async {
    final fake = api();
    fake.routes['POST /standing-orders'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'startDate': ['Datum početka ne može biti u prošlosti.'],
          },
        });
    await pumpAt(tester, fake, '/standing-orders/new');

    await chooseMarko(tester);
    await enterAmount(tester, '50,00');
    await tapButton(tester, 'Zakaži nalog');

    expect(
      find.descendant(
        of: find.widgetWithText(DateField, 'Datum početka'),
        matching: find.text('Datum početka ne može biti u prošlosti.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('izmjena: primalac samo za čitanje, popunjena polja i PUT bez primaoca', (tester) async {
    final start = DateTime(today.year, today.month, today.day + 3);
    final order = standingOrderJson(
      startDate: DateFormatter.apiDate(start),
      nextExecutionAt: DateTime(start.year, start.month, start.day, 8).toUtc().toIso8601String(),
    );
    final fake = api(order: order);
    await pumpAt(tester, fake, '/standing-orders/9/edit');

    expect(find.widgetWithText(AppBar, 'Izmjena naloga'), findsOneWidget);
    expect(find.text('Primalac se ne mijenja. Za drugog primaoca napravite novi nalog.'), findsOneWidget);
    expect(find.text('350,00'), findsOneWidget);
    expect(find.text('Sljedeće izvršenje: ${DateFormatter.date(start)}'), findsOneWidget);

    await enterAmount(tester, '400,00');
    await tapButton(tester, 'Sačuvaj izmjene');

    final sent = fake.sent('PUT', '/standing-orders/9');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {
      'sourceCardId': 7,
      'amount': 400,
      'frequency': 'Monthly',
      'startDate': DateFormatter.apiDate(start),
      'endDate': null,
      'note': 'Kirija',
    });
  });

  testWidgets('izmjena izvršavanog naloga ne nudi promjenu početka', (tester) async {
    await pumpAt(tester, api(executions: [executionJson()]), '/standing-orders/9/edit');

    final field = tester.widget<DateField>(find.widgetWithText(DateField, 'Datum početka'));
    expect(field.enabled, isFalse);
    expect(find.text('Ne mijenja se jer je nalog već izvršavan.'), findsOneWidget);
  });

  testWidgets('izmjena pauziranog naloga zadržava njegovu neaktivnu karticu', (tester) async {
    final fake = api(
      order: standingOrderJson(status: 'Paused', nextExecutionAt: null, sourceCardId: 12),
      activeCards: [cardJson()],
    );
    fake.routes['GET /cards/12'] =
        (_) => json(200, cardJson(id: 12, name: 'Stara', last4: '1111', status: 'Blocked', isDefault: false));
    await pumpAt(tester, fake, '/standing-orders/9/edit');

    expect(find.text('Stara •••• 1111'), findsOneWidget);
    expect(find.textContaining('Nalog je pauziran. Ako ga nastavite'), findsOneWidget);
  });

  testWidgets('izmjena aktivnog naloga bez promjene termina pokazuje termin sa servera', (tester) async {
    // Server je preskočio termin koji je danas već plaćen, pa je sljedeći za mjesec, a ne danas
    final next = DateTime(today.year, today.month + 1, today.day, 8);
    final order = standingOrderJson(startDate: DateFormatter.apiDate(today), nextExecutionAt: next.toUtc().toIso8601String());
    await pumpAt(tester, api(order: order, executions: [executionJson()]), '/standing-orders/9/edit');

    expect(find.text('Sljedeće izvršenje: ${DateFormatter.date(next)}'), findsOneWidget);
  });

  testWidgets('jednokratni: greška kraja sa servera stoji ispod polja Datum', (tester) async {
    final fake = api(order: standingOrderJson(frequency: 'Once', endDate: DateFormatter.apiDate(today), startDate: DateFormatter.apiDate(today)));
    fake.routes['PUT /standing-orders/9'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'endDate': ['Nalog u tom periodu nema više nijedno izvršenje.'],
          },
        });
    await pumpAt(tester, fake, '/standing-orders/9/edit');

    await tapButton(tester, 'Sačuvaj izmjene');

    expect(
      find.descendant(
        of: find.widgetWithText(DateField, 'Datum'),
        matching: find.text('Nalog u tom periodu nema više nijedno izvršenje.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('kalendar se otvara sa zatamnjenjem iz dizajna, a ne providnim crnim slojem', (tester) async {
    await pumpAt(tester, api(), '/standing-orders/new');

    await tester.tap(find.widgetWithText(DateField, 'Datum početka'));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.ancestor(of: find.byType(DatePickerDialog), matching: find.byType(DialogBackdrop)), findsOneWidget);
  });
}
