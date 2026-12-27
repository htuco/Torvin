import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

Map<String, dynamic> reversalJson({String status = 'Pending', String? decisionReason}) => {
  'id': 3,
  'transactionId': 1,
  'transactionReferenceNumber': 'TRV-261120-0001',
  'amount': 120,
  'currencyCode': 'BAM',
  'requestedByUserId': 4,
  'requestedByFirstName': 'Amra',
  'requestedByLastName': 'Hodžić',
  'reason': 'Pogrešan iznos, trebalo je 12,00 BAM.',
  'status': status,
  'decisionReason': decisionReason,
  'createdAt': '2026-11-21T10:00:00Z',
  'decidedAt': null,
  'correctiveTransactionId': null,
};

void main() {
  // Transakcija od juče je u roku od 30 dana bez obzira kad se test pokrene
  final yesterday = DateTime.now().toUtc().subtract(const Duration(days: 1));

  FakeApi api({Map<String, dynamic>? transaction, List<Map<String, dynamic>> reversals = const []}) => FakeApi({
    'GET /transactions/1': (_) => json(200, transaction ?? transactionJson(createdAt: yesterday.toIso8601String())),
    'GET /favorite-recipients': (_) => json(200, page([])),
    'GET /reversal-requests': (_) => json(200, page(reversals)),
    'POST /transactions/1/reversal-requests': (req) =>
        json(201, {...reversalJson(), 'reason': jsonDecode(req.body)['reason']}),
    'POST /reversal-requests/3/cancel': (_) => json(200, reversalJson(status: 'Cancelled')),
  });

  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  ButtonStyleButton button(WidgetTester tester, String label) => tester.widget<ButtonStyleButton>(
    find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton)),
  );

  Future<void> openSheet(WidgetTester tester) async {
    await show(tester, find.text('Zatraži poništenje'));
    await tester.tap(find.text('Zatraži poništenje'));
    await tester.pumpAndSettle();
  }

  testWidgets('poslan prenos u roku: rok poništenja i dostupno "Zatraži poništenje"', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/1');
    await show(tester, find.text('Zatraži poništenje'));

    final deadline = DateFormatter.dateTimeComma(yesterday.add(const Duration(days: 30)));
    expect(find.text('Poništenje možete zatražiti do $deadline. Zahtjev pregleda administrator.'), findsOneWidget);
    expect(find.byIcon(LucideIcons.clock), findsOneWidget);
    expect(button(tester, 'Zatraži poništenje').onPressed, isNotNull);
    final query = fake.sent('GET', '/reversal-requests').single.url.queryParameters;
    expect(query['transactionId'], '1');
    expect(query['pageSize'], '1');
  });

  testWidgets('transakcija starija od 30 dana: dugme onemogućeno uz poruku servera', (tester) async {
    await pumpAt(tester, api(transaction: transactionJson(createdAt: '2026-01-10T09:15:00Z')), '/transactions/1');
    await show(tester, find.text('Zatraži poništenje'));

    expect(button(tester, 'Zatraži poništenje').onPressed, isNull);
    expect(find.text('Poništenje se može tražiti najviše 30 dana od transakcije.'), findsOneWidget);
  });

  testWidgets('poništena transakcija: dugme onemogućeno uz razlog', (tester) async {
    final reversed = transactionJson(
      createdAt: yesterday.toIso8601String(),
      statusCode: 'Reversed',
      statusName: 'Poništena',
    );
    await pumpAt(tester, api(transaction: reversed), '/transactions/1');
    await show(tester, find.text('Zatraži poništenje'));

    expect(button(tester, 'Zatraži poništenje').onPressed, isNull);
    expect(find.text('Poništiti se može samo uspješan prenos ili plaćen zahtjev za novac.'), findsOneWidget);
  });

  testWidgets('primljena transakcija nema poništenje i ne pita server', (tester) async {
    final fake = api(
      transaction: transactionJson(direction: 'Received', createdAt: yesterday.toIso8601String()),
    );
    await pumpAt(tester, fake, '/transactions/1');

    expect(find.text('Zatraži poništenje'), findsNothing);
    expect(fake.sent('GET', '/reversal-requests'), isEmpty);
  });

  testWidgets('zahtjev na čekanju: status, razlog i otkazivanje tek poslije potvrde', (tester) async {
    final fake = api(reversals: [reversalJson()]);
    await pumpAt(tester, fake, '/transactions/1');
    await show(tester, find.text('Otkaži zahtjev'));

    expect(find.text('Zahtjev za poništenje'), findsOneWidget);
    expect(find.text('Na čekanju'), findsOneWidget);
    expect(find.text('Pogrešan iznos, trebalo je 12,00 BAM.'), findsOneWidget);
    expect(find.text('Zatraži poništenje'), findsNothing);

    await tester.tap(find.text('Otkaži zahtjev'));
    await tester.pumpAndSettle();
    expect(find.text('Otkazati zahtjev za poništenje?'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(TorvinDialog), matching: find.text('Otkaži zahtjev')));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/reversal-requests/3/cancel'), hasLength(1));
    expect(find.text('Zahtjev za poništenje je otkazan.'), findsOneWidget);
    // Sekcija se učita iznova
    expect(fake.sent('GET', '/reversal-requests'), hasLength(2));
  });

  testWidgets('odbijen zahtjev pokazuje obrazloženje odluke, bez akcija', (tester) async {
    await pumpAt(
      tester,
      api(
        reversals: [reversalJson(status: 'Rejected', decisionReason: 'Primalac je potvrdio ispravan iznos.')],
      ),
      '/transactions/1',
    );
    await show(tester, find.text('Obrazloženje odluke'));

    expect(find.text('Odbijen'), findsOneWidget);
    expect(find.text('Primalac je potvrdio ispravan iznos.'), findsOneWidget);
    expect(find.text('Za ovu transakciju već postoji zahtjev za poništenje.'), findsOneWidget);
    expect(find.text('Otkaži zahtjev'), findsNothing);
    expect(find.text('Zatraži poništenje'), findsNothing);
  });

  testWidgets('poslije otkazanog zahtjeva može se poslati novi', (tester) async {
    await pumpAt(tester, api(reversals: [reversalJson(status: 'Cancelled')]), '/transactions/1');
    await show(tester, find.text('Zatraži poništenje'));

    expect(button(tester, 'Zatraži poništenje').onPressed, isNotNull);
    expect(find.text('Otkazan'), findsNothing);
  });

  testWidgets('kad se stanje poništenja ne učita, ide poruka backenda i ponovni pokušaj, a dugme se ne nudi', (
    tester,
  ) async {
    final fake = api();
    fake.routes['GET /reversal-requests'] = (_) => json(500, {'message': 'Servis trenutno nije dostupan.'});
    await pumpAt(tester, fake, '/transactions/1');
    await show(tester, find.text('Servis trenutno nije dostupan.'));

    expect(find.text('Poništenje se nije učitalo'), findsOneWidget);
    expect(find.text('Zatraži poništenje'), findsNothing);

    fake.routes['GET /reversal-requests'] = (_) => json(200, page([]));
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    await show(tester, find.text('Zatraži poništenje'));
    expect(fake.sent('GET', '/reversal-requests'), hasLength(2));
  });

  testWidgets('sheet (1q): iznos, primalac i datum, a bez razloga ili s 9 znakova ne šalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/1');
    await openSheet(tester);

    expect(find.text('Zahtjev za poništenje'), findsOneWidget);
    expect(find.text('−120,00 BAM · Marko Petrović · ${DateFormatter.date(yesterday)}'), findsOneWidget);
    expect(find.text('Odgovor dobijate u Obavijestima.'), findsOneWidget);

    await tester.tap(find.text('Pošalji zahtjev'));
    await tester.pumpAndSettle();
    expect(find.text(Validators.reasonRequiredMessage), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'a' * 9);
    await tester.pump();
    expect(find.text('9 / 500'), findsOneWidget);
    await tester.tap(find.text('Pošalji zahtjev'));
    await tester.pumpAndSettle();
    expect(find.text(Validators.reversalReasonMessage), findsOneWidget);
    expect(fake.sent('POST', '/transactions/1/reversal-requests'), isEmpty);
  });

  testWidgets('ispravan razlog se šalje bez razmaka na krajevima, sheet se zatvori, a sekcija osvježi', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/1');
    await openSheet(tester);

    await tester.enterText(find.byType(TextField), '  Pogrešan iznos, trebalo je 12,00 BAM.  ');
    await tester.tap(find.text('Pošalji zahtjev'));
    await tester.pumpAndSettle();

    final sent = fake.sent('POST', '/transactions/1/reversal-requests');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'reason': 'Pogrešan iznos, trebalo je 12,00 BAM.'});
    expect(find.text('Pošalji zahtjev'), findsNothing);
    expect(find.text('Zahtjev za poništenje je poslan.'), findsOneWidget);
    expect(fake.sent('GET', '/reversal-requests'), hasLength(2));
  });

  testWidgets('greška servera ostaje u sheetu: polje ispod obrazloženja, a pravilo poništenja ispod forme', (
    tester,
  ) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/1');
    await openSheet(tester);

    fake.routes['POST /transactions/1/reversal-requests'] = (_) => json(400, {
      'message': 'Podaci nisu ispravni.',
      'errors': {
        'reason': ['Razlog mora imati 10–500 znakova.'],
      },
    });
    await tester.enterText(find.byType(TextField), 'Pogrešan iznos, trebalo je 12,00 BAM.');
    await tester.tap(find.text('Pošalji zahtjev'));
    await tester.pumpAndSettle();
    expect(find.text('Razlog mora imati 10–500 znakova.'), findsOneWidget);
    expect(find.text('Pošalji zahtjev'), findsOneWidget);

    fake.routes['POST /transactions/1/reversal-requests'] = (_) =>
        json(400, {'message': 'Za ovu transakciju već postoji zahtjev za poništenje.'});
    await tester.enterText(find.byType(TextField), 'Pogrešan iznos, trebalo je 12,00 BAM!');
    // Izmjena polja briše grešku servera tek u sljedećem okviru
    await tester.pump();
    await tester.tap(find.text('Pošalji zahtjev'));
    await tester.pumpAndSettle();
    expect(find.text('Za ovu transakciju već postoji zahtjev za poništenje.'), findsOneWidget);
    expect(find.text('Zahtjev za poništenje je poslan.'), findsNothing);
  });

  testWidgets('X zatvara sheet bez slanja', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/1');
    await openSheet(tester);

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(find.text('Pošalji zahtjev'), findsNothing);
    expect(fake.sent('POST', '/transactions/1/reversal-requests'), isEmpty);
  });
}
