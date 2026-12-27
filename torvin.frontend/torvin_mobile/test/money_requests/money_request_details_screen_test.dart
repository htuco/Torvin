import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

Map<String, dynamic> moneyRequestJson({
  String direction = 'Received',
  String status = 'Pending',
  String currency = 'BAM',
  String? rejectionReason,
  int? transactionId,
}) =>
    {
      'id': 4,
      'direction': direction,
      'counterpartyUserId': 5,
      'counterpartyFirstName': 'Marko',
      'counterpartyLastName': 'Petrović',
      'amount': 30,
      'currencyId': 1,
      'currencyCode': currency,
      'note': 'Karte za kino',
      'status': status,
      'rejectionReason': rejectionReason,
      'createdAt': '2026-11-20T09:15:00Z',
      'respondedAt': null,
      'transactionId': transactionId,
    };

void main() {
  FakeApi api(Map<String, dynamic> request, {List<Map<String, dynamic>>? cards}) => FakeApi({
        'GET /money-requests/4': (_) => json(200, request),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page(cards ?? [cardJson()])),
        'POST /money-requests/4/accept': (_) => json(200, {...request, 'status': 'Accepted'}),
        'POST /money-requests/4/reject': (req) =>
            json(200, {...request, 'status': 'Rejected', 'rejectionReason': jsonDecode(req.body)['reason']}),
        'POST /money-requests/4/cancel': (_) => json(200, {...request, 'status': 'Cancelled'}),
        'POST /money-requests/4/pay': (_) => json(201, transactionJson(typeCode: 'MoneyRequest')),
      });

  Finder inDialog(String text) => find.descendant(of: find.byType(TorvinDialog), matching: find.text(text));

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(find.ancestor(of: find.text(label), matching: find.byWidgetPredicate(
            (widget) => widget is ButtonStyleButton,
          )).first).onPressed !=
      null;

  testWidgets('primljen zahtjev na čekanju nudi Prihvati i Odbij, bez plaćanja i otkazivanja', (tester) async {
    await pumpAt(tester, api(moneyRequestJson()), '/money-requests/4');

    expect(find.text('Marko Petrović'), findsWidgets);
    expect(find.text('Na čekanju'), findsOneWidget);
    expect(find.text('Prihvati'), findsOneWidget);
    expect(find.text('Odbij'), findsOneWidget);
    expect(find.text('Plati'), findsNothing);
    expect(find.text('Otkaži zahtjev'), findsNothing);
  });

  testWidgets('prihvatanje traži potvrdu, jer se prihvaćen zahtjev više ne može odbiti', (tester) async {
    final fake = api(moneyRequestJson());
    await pumpAt(tester, fake, '/money-requests/4');

    await tester.tap(find.text('Prihvati'));
    await tester.pumpAndSettle();
    expect(find.text('Prihvatiti zahtjev za 30,00 BAM?'), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori').last);
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/money-requests/4/accept'), isEmpty);

    await tester.tap(find.text('Prihvati'));
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Prihvati'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/money-requests/4/accept'), hasLength(1));
    expect(find.text('Zahtjev je prihvaćen.'), findsOneWidget);
  });

  testWidgets('greška razloga sa servera stoji ispod polja, a dijalog ostaje otvoren', (tester) async {
    final fake = api(moneyRequestJson());
    fake.routes['POST /money-requests/4/reject'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'reason': ['Razlog mora imati 5–200 znakova.'],
          },
        });
    await pumpAt(tester, fake, '/money-requests/4');

    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Već sam platio gotovinom');
    await tester.tap(inDialog('Odbij'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/money-requests/4/reject'), hasLength(1));
    expect(find.byType(TorvinDialog), findsOneWidget);
    expect(inDialog('Razlog mora imati 5–200 znakova.'), findsOneWidget);
    expect(find.text('Zahtjev je odbijen.'), findsNothing);
  });

  testWidgets('odbijanje bez razloga ne šalje zahtjev i pokazuje poruku ispod polja', (tester) async {
    final fake = api(moneyRequestJson());
    await pumpAt(tester, fake, '/money-requests/4');

    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Odbij'));
    await tester.pumpAndSettle();

    expect(find.text(Validators.reasonRequiredMessage), findsOneWidget);
    expect(fake.sent('POST', '/money-requests/4/reject'), isEmpty);

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(inDialog('Odbij'));
    await tester.pumpAndSettle();
    expect(find.text(Validators.rejectionReasonMessage), findsOneWidget);
    expect(fake.sent('POST', '/money-requests/4/reject'), isEmpty);
  });

  testWidgets('odbijanje s razlogom šalje razlog bez razmaka na krajevima', (tester) async {
    final fake = api(moneyRequestJson());
    await pumpAt(tester, fake, '/money-requests/4');

    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Već sam platio gotovinom  ');
    await tester.tap(inDialog('Odbij'));
    await tester.pumpAndSettle();

    final sent = fake.sent('POST', '/money-requests/4/reject');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'reason': 'Već sam platio gotovinom'});
    expect(find.text('Zahtjev je odbijen.'), findsOneWidget);
  });

  testWidgets('prihvaćen zahtjev se plaća izabranom karticom iste valute, uz potvrdu', (tester) async {
    final fake = api(
      moneyRequestJson(status: 'Accepted'),
      cards: [cardJson(), cardJson(id: 9, name: 'Euro', last4: '9999', currency: 'EUR', isDefault: false)],
    );
    await pumpAt(tester, fake, '/money-requests/4');

    expect(find.text('Prihvati'), findsNothing);
    await tester.tap(find.text('Plati'));
    await tester.pumpAndSettle();

    expect(find.text('Platiti 30,00 BAM?'), findsOneWidget);
    // Kartica u drugoj valuti se ne nudi
    expect(inDialog('Euro •••• 9999'), findsNothing);

    await tester.tap(inDialog('Plati'));
    await tester.pumpAndSettle();

    final sent = fake.sent('POST', '/money-requests/4/pay');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'fromCardId': 7});
    expect(find.text('Plaćeno 30,00 BAM.'), findsOneWidget);
  });

  testWidgets('greška kartice sa servera stoji ispod izbora kartice, a dijalog ostaje otvoren', (tester) async {
    final fake = api(moneyRequestJson(status: 'Accepted'));
    fake.routes['POST /money-requests/4/pay'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'fromCardId': ['Nedovoljno sredstava na kartici •••• 4821.'],
          },
        });
    await pumpAt(tester, fake, '/money-requests/4');

    await tester.tap(find.text('Plati'));
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Plati'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/money-requests/4/pay'), hasLength(1));
    expect(inDialog('Nedovoljno sredstava na kartici •••• 4821.'), findsOneWidget);
    expect(find.text('Plaćeno 30,00 BAM.'), findsNothing);
  });

  testWidgets('bez aktivne kartice u valuti zahtjeva "Plati" je onemogućeno uz razlog', (tester) async {
    await pumpAt(
      tester,
      api(moneyRequestJson(status: 'Accepted'), cards: [cardJson(currency: 'EUR')]),
      '/money-requests/4',
    );

    expect(enabled(tester, 'Plati'), isFalse);
    expect(find.text('Plaćanje traži aktivnu karticu u valuti BAM.'), findsOneWidget);
  });

  for (final status in ['Pending', 'Accepted']) {
    testWidgets('poslan zahtjev ($status) se otkazuje tek poslije potvrde', (tester) async {
      final fake = api(moneyRequestJson(direction: 'Sent', status: status));
      await pumpAt(tester, fake, '/money-requests/4');

      expect(find.text('Prihvati'), findsNothing);
      expect(find.text('Plati'), findsNothing);
      await tester.tap(find.text('Otkaži zahtjev'));
      await tester.pumpAndSettle();
      expect(find.text('Otkazati zahtjev za 30,00 BAM?'), findsOneWidget);

      await tester.tap(inDialog('Otkaži zahtjev'));
      await tester.pumpAndSettle();
      expect(fake.sent('POST', '/money-requests/4/cancel'), hasLength(1));
      expect(find.text('Zahtjev je otkazan.'), findsOneWidget);
    });
  }

  testWidgets('odbijen zahtjev pokazuje razlog i nema akcija', (tester) async {
    await pumpAt(
      tester,
      api(moneyRequestJson(direction: 'Sent', status: 'Rejected', rejectionReason: 'Već sam platio.')),
      '/money-requests/4',
    );

    expect(find.text('Odbijen'), findsOneWidget);
    expect(find.text('Već sam platio.'), findsOneWidget);
    for (final action in ['Prihvati', 'Odbij', 'Plati', 'Otkaži zahtjev', 'Detalji transakcije']) {
      expect(find.text(action), findsNothing);
    }
  });

  testWidgets('plaćen zahtjev vodi na transakciju plaćanja', (tester) async {
    final fake = api(moneyRequestJson(status: 'Paid', transactionId: 1));
    fake.routes['GET /transactions/1'] = (_) => json(200, transactionJson(typeCode: 'MoneyRequest'));
    fake.routes['GET /favorite-recipients'] = (_) => json(200, page([]));
    await pumpAt(tester, fake, '/money-requests/4');

    expect(find.text('Plaćen'), findsOneWidget);
    await tester.tap(find.text('Detalji transakcije'));
    await tester.pumpAndSettle();
    expect(find.text('TRV-261120-0001'), findsOneWidget);
  });

  testWidgets('dok odbijanje traje, "Odbij" ima indikator, a dijalog se ne može zatvoriti', (tester) async {
    const delay = Duration(milliseconds: 300);
    final fast = api(moneyRequestJson());
    final fake = FakeApi(fast.routes, delay: delay);
    await pumpAt(tester, fake, '/money-requests/4', settle: false);
    await tester.pumpAndSettle(delay);

    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Već sam platio gotovinom');
    await tester.tap(inDialog('Odbij'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ButtonLoader), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori').last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TorvinDialog), findsOneWidget);

    await tester.pumpAndSettle(delay);
    expect(find.byType(TorvinDialog), findsNothing);
    expect(find.text('Zahtjev je odbijen.'), findsOneWidget);
  });

  testWidgets('zahtjev koji je otkazao administrator pokazuje njegov razlog', (tester) async {
    final cancelled = {...moneyRequestJson(status: 'Cancelled'), 'cancellationReason': 'Prijava prevare'};
    await pumpAt(tester, api(cancelled), '/money-requests/4');

    expect(find.text('Razlog otkazivanja'), findsOneWidget);
    expect(find.text('Prijava prevare'), findsOneWidget);
  });
}
