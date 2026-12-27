import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/anomalies/data/admin_anomalies_repository.dart';
import 'package:torvin_desktop/features/cards/data/card_providers.dart';
import 'package:torvin_desktop/features/transactions/data/transaction_providers.dart';
import 'package:torvin_desktop/features/users/data/user_providers.dart';

import '../support/fake_api.dart';

const _path = '/admin/anomalies';

Map<String, dynamic> _anomaly({bool flagged = true, String? outcome, String? note}) => {
  'id': flagged ? 1 : 2,
  'transactionId': flagged ? 977 : 978,
  'referenceNumber': flagged ? 'TRV-2026-000977' : 'TRV-2026-000978',
  'senderUserId': 5,
  'senderCardId': 11,
  'senderFirstName': 'Amra',
  'senderLastName': 'Hodžić',
  'receiverFirstName': 'Emir',
  'receiverLastName': 'Sarić',
  'amount': 2500,
  'currencyCode': 'BAM',
  'transactionCreatedAt': '2026-05-04T02:00:00Z',
  'score': flagged ? 0.81 : 0.12,
  'amountScore': 0.4,
  'frequencyScore': 0,
  'timeScore': 0.16,
  'recipientScore': 0.25,
  'isAnomaly': flagged,
  'createdAt': '2026-05-04T02:01:00Z',
  'reviewOutcome': outcome,
  'reviewNote': note,
  'reviewedAt': outcome == null ? null : '2026-05-04T08:00:00Z',
  'reviewedByFirstName': outcome == null ? null : 'Lejla',
  'reviewedByLastName': outcome == null ? null : 'Mujić',
};

FakeApi _api() => FakeApi({
  'GET $_path': (request) =>
      page([_anomaly(), if (request.url.queryParameters['isAnomaly'] == 'false') _anomaly(flagged: false)]),
});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('podrazumijevano je šta čeka pregled, a filter dodaje pregledane i provjerene', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, '/anomalies', session: adminSession());
    expect(find.text('Čeka pregled: 1'), findsOneWidget);
    expect(api.sent('GET', _path).last.url.queryParameters['reviewed'], 'false');
    expect(find.text('81 %'), findsOneWidget);
    expect(find.byTooltip('Označena kao anomalija'), findsOneWidget);
    expect(find.text('12 %'), findsNothing);

    await _tap(tester, find.byType(DropdownButton<AnomalyView>));
    await _tap(tester, find.text('Sve provjerene').last);

    expect(find.text('12 %'), findsOneWidget);
    expect(find.byTooltip('Označena kao anomalija'), findsOneWidget);
    expect(api.sent('GET', _path).last.url.queryParameters, {'page': '1', 'pageSize': '10', 'isAnomaly': 'false'});
  });

  testWidgets('panel ima doprinose signala i otvara transakciju', (tester) async {
    final container = await pumpAdminAt(tester, _api(), '/anomalies', session: adminSession());
    await _tap(tester, find.text('TRV-2026-000977'));
    expect(find.text('Neuobičajen iznos'), findsOneWidget);
    expect(find.text('40 %'), findsOneWidget);

    await _tap(tester, find.text('Otvori transakciju'));
    expect(container.read(selectedTransactionProvider), 977);
    expect(find.text('Neuobičajen iznos'), findsNothing);

    await _tap(tester, find.text('Nazad'));
    expect(find.text('Neuobičajen iznos'), findsOneWidget);
    expect(find.text('Nazad'), findsNothing);
  });

  testWidgets('panel otvara pošiljaoca, a nova prijava ne nasljeđuje izbor', (tester) async {
    final container = await pumpAdminAt(tester, _api(), '/anomalies', session: adminSession());
    await _tap(tester, find.text('TRV-2026-000977'));
    await _tap(tester, find.text('Otvori korisnika'));
    expect(container.read(selectedUserProvider), 5);

    await _tap(tester, find.byTooltip('Korisnički meni'));
    await _tap(tester, find.text('Odjava'));
    await _tap(tester, find.text('Odjavi se'));
    expect(container.read(selectedUserProvider), isNull);
  });

  testWidgets('prazna lista i greška liste imaju svoj tekst, a ponovni pokušaj vraća i broj', (tester) async {
    var fail = true;
    final api = FakeApi({
      'GET $_path': (_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : page([]),
    });
    await pumpAdminAt(tester, api, '/anomalies', session: adminSession());
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Ništa ne čeka pregled'), findsOneWidget);
    expect(find.text('Čeka pregled: 0'), findsOneWidget);
  });

  testWidgets('s otvorenim panelom na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    await pumpAdminAt(tester, _api(), '/anomalies', session: adminSession());
    await _tap(tester, find.text('TRV-2026-000977'));
    await _tap(tester, find.byType(ThemeModeButton));

    expect(tester.takeException(), isNull);
  });

  group('ishod pregleda', () {
    Future<void> openDialog(WidgetTester tester) async {
      await _tap(tester, find.text('TRV-2026-000977'));
      await _tap(tester, find.text('Upiši ishod pregleda'));
    }

    Finder note() => find.descendant(of: find.byType(TorvinDialog), matching: find.byType(TextField));

    testWidgets('sumnjivo traži napomenu, a poslije vodi na karticu', (tester) async {
      var reviewed = false;
      final api = FakeApi({
        'GET $_path': (_) => page([if (!reviewed) _anomaly()]),
        'POST $_path/1/review': (_) {
          reviewed = true;
          return json(200, _anomaly(outcome: 'Suspicious', note: 'Ne javlja se'));
        },
      });
      final container = await pumpAdminAt(tester, api, '/anomalies', session: adminSession());
      await openDialog(tester);

      await _tap(tester, find.text('Sačuvaj ishod'));
      expect(find.text('Izaberite ishod pregleda.'), findsOneWidget);
      await _tap(tester, find.text('Sumnjivo'));
      expect(find.text('Izaberite ishod pregleda.'), findsNothing);
      await _tap(tester, find.text('Sačuvaj ishod'));
      expect(find.text(Validators.reviewNoteRequiredMessage), findsOneWidget);
      // Za "U redu" napomena nije obavezna, pa greška nestane odmah
      await _tap(tester, find.text('U redu'));
      expect(find.text(Validators.reviewNoteRequiredMessage), findsNothing);
      await _tap(tester, find.text('Sumnjivo'));
      expect(api.sent('POST', '$_path/1/review'), isEmpty);

      await tester.enterText(note(), 'Ne javlja se');
      await _tap(tester, find.text('Sačuvaj ishod'));
      expect(jsonDecode(api.sent('POST', '$_path/1/review').single.body), {'outcome': 'Suspicious', 'note': 'Ne javlja se'});

      // Red je ispao iz filtera "Čeka pregled", a panel pokazuje ishod
      expect(find.text('Ništa ne čeka pregled'), findsOneWidget);
      expect(find.text('Ishod pregleda je sačuvan.'), findsOneWidget);
      expect(find.text('Lejla Mujić'), findsOneWidget);
      expect(find.text('Upiši ishod pregleda'), findsNothing);
      await _tap(tester, find.text('Otvori karticu pošiljaoca'));
      expect(container.read(selectedCardProvider), 11);
    });

    testWidgets('"U redu" ide bez napomene i ne nudi karticu', (tester) async {
      final api = FakeApi({
        'GET $_path': (_) => page([_anomaly()]),
        'POST $_path/1/review': (_) => json(200, _anomaly(outcome: 'Cleared')),
      });
      await pumpAdminAt(tester, api, '/anomalies', session: adminSession());
      await openDialog(tester);
      await _tap(tester, find.text('U redu'));
      await _tap(tester, find.text('Sačuvaj ishod'));

      expect(jsonDecode(api.sent('POST', '$_path/1/review').single.body), {'outcome': 'Cleared', 'note': null});
      expect(find.text('Otvori karticu pošiljaoca'), findsNothing);
    });

    testWidgets('kad je drugi admin bio brži, poruka stoji u dijalogu, a panel pokaže njegov ishod', (tester) async {
      var other = false;
      final api = FakeApi({
        'GET $_path': (_) => page([other ? _anomaly(outcome: 'Cleared', note: 'Potvrđeno') : _anomaly()]),
        'POST $_path/1/review': (_) {
          other = true;
          return json(400, {'message': 'Transakcija je već pregledana. Osvježite podatke.'});
        },
      });
      await pumpAdminAt(tester, api, '/anomalies', session: adminSession());
      await openDialog(tester);
      await _tap(tester, find.text('U redu'));
      await _tap(tester, find.text('Sačuvaj ishod'));
      expect(find.textContaining('Transakcija je već pregledana', findRichText: true), findsOneWidget);

      await _tap(tester, find.byType(TorvinCloseButton));
      expect(find.text('Potvrđeno'), findsOneWidget);
      expect(find.text('Upiši ishod pregleda'), findsNothing);
    });

    testWidgets('transakcija ispod praga se ne pregleda', (tester) async {
      await pumpAdminAt(tester, _api(), '/anomalies', session: adminSession());
      await _tap(tester, find.byType(DropdownButton<AnomalyView>));
      await _tap(tester, find.text('Sve provjerene').last);
      await _tap(tester, find.text('TRV-2026-000978'));
      expect(find.text('Ispod praga'), findsOneWidget);
      expect(find.text('Upiši ishod pregleda'), findsNothing);
    });
  });
}
