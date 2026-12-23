import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/transactions/data/transaction_providers.dart';

import '../support/fake_api.dart';

const _path = '/admin/money-requests';

Map<String, dynamic> _request({String status = 'Paid'}) => {
  'id': 41,
  'requesterUserId': 5,
  'requesterFirstName': 'Amra',
  'requesterLastName': 'Hodžić',
  'payerUserId': 6,
  'payerFirstName': 'Emir',
  'payerLastName': 'Sarić',
  'amount': 100000,
  'currencyCode': 'BAM',
  'note': 'Večera',
  'status': status,
  'rejectionReason': status == 'Rejected' ? 'Nisam bio tamo.' : null,
  'createdAt': '2026-05-04T10:00:00Z',
  'respondedAt': '2026-05-05T10:00:00Z',
  'transactionId': status == 'Paid' ? 977 : null,
};

FakeApi _api({String status = 'Paid', bool Function()? failList, bool empty = false}) => FakeApi({
  'GET $_path': (request) => failList?.call() ?? false
      ? json(503, {'message': 'Servis nije dostupan.'})
      : page(
          [if (!empty) _request(status: status)],
          totalCount: empty ? 0 : 23,
          page: int.parse(request.url.queryParameters['page']!),
        ),
  'GET $_path/41': (_) => json(200, _request(status: status)),
});

List<Map<String, String>> _lists(FakeApi api) => [
  for (final http.Request request in api.sent('GET', _path))
    if (request.url.queryParameters['pageSize'] == '10') request.url.queryParameters,
];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista ima obje strane, a filteri idu na server i vraćaju prvu stranicu', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, _path.replaceFirst('/admin', ''), session: adminSession());

    expect(find.text('23 ukupno'), findsOneWidget);
    expect(find.text('Amra Hodžić'), findsOneWidget);
    expect(find.text('Emir Sarić'), findsOneWidget);

    await _tap(tester, find.text('2'));
    expect(_lists(api).last['page'], '2');

    await _tap(tester, find.byType(DropdownButton<MoneyRequestStatus?>));
    await _tap(tester, find.text('Odbijen').last);
    await tester.enterText(find.byType(TextField), 'Amra Hodžić');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(_lists(api).last, {'page': '1', 'pageSize': '10', 'status': 'Rejected', 'fts': 'Amra Hodžić'});
  });

  testWidgets('plaćen zahtjev otvara svoju transakciju', (tester) async {
    final container = await pumpAdminAt(tester, _api(), '/money-requests', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));
    expect(find.text('Večera'), findsOneWidget);

    await _tap(tester, find.text('Otvori transakciju'));

    expect(container.read(selectedTransactionProvider), 977);
    expect(find.text('Zahtjev za novac'), findsNothing);
  });

  testWidgets('odbijen zahtjev ima razlog, a nema transakciju', (tester) async {
    await pumpAdminAt(tester, _api(status: 'Rejected'), '/money-requests', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));

    expect(find.text('Nisam bio tamo.'), findsOneWidget);
    expect(find.text('Otvori transakciju'), findsNothing);
  });

  testWidgets('prazna lista bez filtera i s filterom imaju svoj tekst', (tester) async {
    await pumpAdminAt(tester, _api(empty: true), '/money-requests', session: adminSession());
    expect(find.text('Još nema zahtjeva za novac'), findsOneWidget);

    await _tap(tester, find.byType(DropdownButton<MoneyRequestStatus?>));
    await _tap(tester, find.text('Plaćen').last);
    expect(find.text('Nema zahtjeva za ove filtere'), findsOneWidget);

    await _tap(tester, find.text('Ukloni filtere'));
    expect(find.text('Još nema zahtjeva za novac'), findsOneWidget);
  });

  testWidgets('greška liste pokazuje poruku servera i ponovni pokušaj', (tester) async {
    var fail = true;
    await pumpAdminAt(tester, _api(failList: () => fail), '/money-requests', session: adminSession());
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Amra Hodžić'), findsOneWidget);
    expect(find.text('23 ukupno'), findsOneWidget);
  });

  testWidgets('s otvorenim panelom na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    await pumpAdminAt(tester, _api(), '/money-requests', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.byType(ThemeModeButton));

    expect(tester.takeException(), isNull);
  });
}
