import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/transactions/data/transaction_providers.dart';
import 'package:torvin_desktop/features/users/data/user_providers.dart';

import '../support/fake_api.dart';

const _path = '/admin/anomalies';

Map<String, dynamic> _anomaly({bool flagged = true}) => {
  'id': flagged ? 1 : 2,
  'transactionId': flagged ? 977 : 978,
  'referenceNumber': flagged ? 'TRV-2026-000977' : 'TRV-2026-000978',
  'senderUserId': 5,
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
  testWidgets('podrazumijevano su samo označene, a filter dodaje i provjerene', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, '/anomalies', session: adminSession());
    expect(find.text('1 označeno'), findsOneWidget);
    expect(find.text('81 %'), findsOneWidget);
    expect(find.byTooltip('Označena kao anomalija'), findsOneWidget);
    expect(find.text('12 %'), findsNothing);

    await _tap(tester, find.byType(DropdownButton<bool>));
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
  });

  testWidgets('panel otvara pošiljaoca, a nova prijava ne nasljeđuje izbor', (tester) async {
    final container = await pumpAdminAt(tester, _api(), '/anomalies', session: adminSession());
    await _tap(tester, find.text('TRV-2026-000977'));
    await _tap(tester, find.text('Otvori korisnika'));
    expect(container.read(selectedUserProvider), 5);

    await _tap(tester, find.byTooltip('Korisnički meni'));
    await _tap(tester, find.text('Odjava'));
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
    expect(find.text('Nema označenih transakcija'), findsOneWidget);
    expect(find.text('0 označeno'), findsOneWidget);
  });

  testWidgets('s otvorenim panelom na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    await pumpAdminAt(tester, _api(), '/anomalies', session: adminSession());
    await _tap(tester, find.text('TRV-2026-000977'));
    await _tap(tester, find.byType(ThemeModeButton));

    expect(tester.takeException(), isNull);
  });
}
