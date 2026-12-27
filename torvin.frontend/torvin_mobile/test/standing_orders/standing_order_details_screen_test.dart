import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/notifications/data/notification_providers.dart';

import '../support/fake_api.dart';

Map<String, dynamic> standingOrderJson({
  int id = 9,
  String status = 'Active',
  String frequency = 'Monthly',
  String startDate = '2026-12-01',
  String? endDate,
  String? nextExecutionAt = '2027-01-01T07:00:00Z',
  int sourceCardId = 7,
  String? note = 'Kirija',
}) =>
    {
      'id': id,
      'userId': 3,
      'ownerFirstName': 'Amra',
      'ownerLastName': 'Hodžić',
      'sourceCardId': sourceCardId,
      'sourceCardName': 'Glavna',
      'sourceCardLast4': '4821',
      'isSourceCardActive': true,
      'currencyCode': 'BAM',
      'recipientUserId': 5,
      'recipientFirstName': 'Marko',
      'recipientLastName': 'Petrović',
      'amount': 350,
      'note': note,
      'frequency': frequency,
      'startDate': startDate,
      'endDate': endDate,
      'nextExecutionAt': nextExecutionAt,
      'status': status,
      'createdAt': '2026-11-20T09:15:00Z',
    };

Map<String, dynamic> executionJson({
  int id = 1,
  String status = 'Succeeded',
  int attempt = 1,
  String? failureReason,
  int? transactionId = 1,
}) =>
    {
      'id': id,
      'scheduledFor': '2026-12-01T07:00:00Z',
      'attemptNumber': attempt,
      'status': status,
      'failureReason': failureReason,
      'transactionId': transactionId,
      'createdAt': '2026-12-01T07:00:05Z',
    };

void main() {
  FakeApi api(Map<String, dynamic> order, {List<Map<String, dynamic>> executions = const []}) => FakeApi({
        'GET /standing-orders/9': (_) => json(200, order),
        'GET /standing-orders/9/executions': (_) => json(200, page(executions)),
        'POST /standing-orders/9/pause': (_) => json(200, {...order, 'status': 'Paused', 'nextExecutionAt': null}),
        'POST /standing-orders/9/resume': (_) => json(200, {...order, 'status': 'Active'}),
        'POST /standing-orders/9/cancel': (_) => json(200, {...order, 'status': 'Cancelled', 'nextExecutionAt': null}),
      });

  Finder inDialog(String text) => find.descendant(of: find.byType(TorvinDialog), matching: find.text(text));

  testWidgets('aktivan nalog: podaci, sljedeće izvršenje i akcije Pauziraj, Izmijeni, Otkaži', (tester) async {
    await pumpAt(tester, api(standingOrderJson()), '/standing-orders/9');

    expect(find.text('Marko Petrović'), findsOneWidget);
    expect(find.text('350,00 BAM'), findsOneWidget);
    expect(find.text('Aktivan'), findsOneWidget);
    expect(find.text('Mjesečno'), findsOneWidget);
    expect(find.text('Glavna •••• 4821'), findsOneWidget);
    expect(find.text('01.12.2026'), findsOneWidget);
    expect(find.text('Bez kraja'), findsOneWidget);
    expect(find.text(DateFormatter.dateTimeComma(DateTime.parse('2027-01-01T07:00:00Z'))), findsOneWidget);
    expect(find.text('Kirija'), findsOneWidget);
    expect(find.text('Pauziraj'), findsOneWidget);
    expect(find.text('Nastavi'), findsNothing);
    expect(find.text('Izmijeni'), findsOneWidget);
    expect(find.text('Otkaži nalog'), findsOneWidget);
  });

  testWidgets('pauza šalje zahtjev i javlja uspjeh, a pauziran nalog nudi Nastavi', (tester) async {
    final fake = api(standingOrderJson());
    await pumpAt(tester, fake, '/standing-orders/9');

    fake.routes['GET /standing-orders/9'] = (_) => json(200, standingOrderJson(status: 'Paused', nextExecutionAt: null));
    await tester.tap(find.text('Pauziraj'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/standing-orders/9/pause'), hasLength(1));
    expect(find.text('Nalog za 350,00 BAM je pauziran.'), findsOneWidget);
    expect(find.text('Pauziran'), findsOneWidget);
    expect(find.text('Nastavi'), findsOneWidget);
    expect(find.text('Sljedeće izvršenje'), findsNothing);
  });

  testWidgets('nalog s neaktivnom karticom se ne može nastaviti, a ekran kaže zašto', (tester) async {
    final fake = api({...standingOrderJson(status: 'Paused', nextExecutionAt: null), 'isSourceCardActive': false});
    await pumpAt(tester, fake, '/standing-orders/9');

    expect(find.textContaining('Kartica •••• 4821 nije aktivna.'), findsOneWidget);
    await tester.tap(find.text('Nastavi'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/standing-orders/9/resume'), isEmpty);
  });

  testWidgets('nova notifikacija učita otvorene detalje bez ručnog osvježavanja', (tester) async {
    final fake = api(standingOrderJson());
    final container = await pumpAt(tester, fake, '/standing-orders/9');
    expect(find.text('Aktivan'), findsOneWidget);

    fake.routes['GET /standing-orders/9'] = (_) => json(200, standingOrderJson(status: 'Completed', nextExecutionAt: null));
    container.read(newNotificationsProvider.notifier).arrived();
    await tester.pumpAndSettle();

    expect(find.text('Aktivan'), findsNothing);
  });

  testWidgets('otkazivanje traži potvrdu, a X ne šalje ništa', (tester) async {
    final fake = api(standingOrderJson());
    await pumpAt(tester, fake, '/standing-orders/9');

    await tester.ensureVisible(find.text('Otkaži nalog'));
    await tester.tap(find.text('Otkaži nalog'));
    await tester.pumpAndSettle();
    expect(find.text('Otkazati nalog za 350,00 BAM?'), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori').last);
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/standing-orders/9/cancel'), isEmpty);

    fake.routes['GET /standing-orders/9'] =
        (_) => json(200, standingOrderJson(status: 'Cancelled', nextExecutionAt: null));
    await tester.tap(find.text('Otkaži nalog'));
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Otkaži nalog'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/standing-orders/9/cancel'), hasLength(1));
    expect(find.text('Nalog za 350,00 BAM je otkazan.'), findsOneWidget);
    expect(find.text('Otkazan'), findsOneWidget);
    expect(find.text('Izmijeni'), findsNothing);
    expect(find.text('Otkaži nalog'), findsNothing);
  });

  testWidgets('greška servera pri akciji je poruka servera, a nalog se osvježi', (tester) async {
    final fake = api(standingOrderJson(status: 'Paused', nextExecutionAt: null));
    fake.routes['POST /standing-orders/9/resume'] = (_) => json(400, {
          'message': 'Kartica naloga nije aktivna. Odaberite drugu karticu izmjenom naloga.',
        });
    await pumpAt(tester, fake, '/standing-orders/9');

    await tester.tap(find.text('Nastavi'));
    await tester.pumpAndSettle();

    expect(find.text('Kartica naloga nije aktivna. Odaberite drugu karticu izmjenom naloga.'), findsOneWidget);
    expect(fake.sent('GET', '/standing-orders/9'), hasLength(2));
  });

  testWidgets('historija pokušaja: uspjeh vodi na transakciju, a neuspjeh ima razlog', (tester) async {
    final fake = api(standingOrderJson(), executions: [
      executionJson(id: 2, status: 'Failed', attempt: 2, failureReason: 'Nedovoljno sredstava.', transactionId: null),
      executionJson(),
    ]);
    fake.routes['GET /transactions/1'] = (_) => json(200, transactionJson());
    await pumpAt(tester, fake, '/standing-orders/9');

    await tester.scrollUntilVisible(find.text('Nedovoljno sredstava.'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Historija pokušaja'), findsOneWidget);
    expect(find.text('Neuspješno'), findsOneWidget);
    expect(find.text('Uspješno'), findsOneWidget);
    expect(find.textContaining('pokušaj 2'), findsOneWidget);

    await tester.ensureVisible(find.text('Uspješno'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uspješno'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Detalji transakcije'), findsOneWidget);
  });

  testWidgets('filter ishoda ide na server, a prazan rezultat vraća na sve', (tester) async {
    final fake = api(standingOrderJson());
    fake.routes['GET /standing-orders/9/executions'] = (request) =>
        json(200, page([if (request.url.queryParameters['status'] != 'Failed') executionJson()]));
    await pumpAt(tester, fake, '/standing-orders/9');
    Future<void> tap(String label) async {
      await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Neuspješni');
    expect(fake.sent('GET', '/standing-orders/9/executions').last.url.queryParameters['status'], 'Failed');
    expect(find.text('Nema neuspješnih pokušaja'), findsOneWidget);

    await tap('Prikaži sve');
    expect(find.text('Uspješno'), findsOneWidget);
  });

  testWidgets('nalog bez pokušaja ima prazno stanje historije', (tester) async {
    await pumpAt(tester, api(standingOrderJson()), '/standing-orders/9');

    await tester.scrollUntilVisible(find.text('Nalog još nije izvršavan'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Nalog još nije izvršavan'), findsOneWidget);
    expect(find.text('Neuspješni'), findsNothing);
  });

  testWidgets('jednokratni nalog ima Datum, bez reda Kraj', (tester) async {
    await pumpAt(
      tester,
      api(standingOrderJson(frequency: 'Once', endDate: '2026-12-01')),
      '/standing-orders/9',
    );

    expect(find.text('Jednokratno'), findsOneWidget);
    expect(find.text('Datum'), findsOneWidget);
    expect(find.text('Kraj'), findsNothing);
  });

  testWidgets('nalog koji je otkazao administrator pokazuje njegov razlog', (tester) async {
    final cancelled = {...standingOrderJson(status: 'Cancelled'), 'cancellationReason': 'Prijava prevare'};
    await pumpAt(tester, api(cancelled), '/standing-orders/9');

    expect(find.text('Razlog otkazivanja'), findsOneWidget);
    expect(find.text('Prijava prevare'), findsOneWidget);
  });
}
