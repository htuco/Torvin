import 'dart:convert';

import 'package:material_ui/material_ui.dart';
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

  Finder inDialog(Finder finder) => find.descendant(of: find.byType(TorvinDialog), matching: finder);

  testWidgets('otkazivanje otvorenog zahtjeva traži razlog, pa osvježi panel i listu', (tester) async {
    final api = _api(status: 'Pending');
    api.routes['POST $_path/41/cancel'] = (request) {
      final cancelled = {
        ..._request(status: 'Cancelled'),
        'cancellationReason': (jsonDecode(request.body) as Map)['reason'],
      };
      api.routes['GET $_path/41'] = (_) => json(200, cancelled);
      return json(200, cancelled);
    };
    await pumpAdminAt(tester, api, '/money-requests', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.text('Otkaži zahtjev'));

    await _tap(tester, inDialog(find.text('Otkaži zahtjev')));
    expect(find.text(Validators.reasonRequiredMessage), findsOneWidget);
    expect(api.sent('POST', '$_path/41/cancel'), isEmpty);

    await tester.enterText(inDialog(find.byType(TextField)), '  Prijava prevare ');
    await _tap(tester, inDialog(find.text('Otkaži zahtjev')));

    expect(jsonDecode(api.sent('POST', '$_path/41/cancel').single.body), {'reason': 'Prijava prevare'});
    expect(find.text('Zahtjev za novac je otkazan.'), findsOneWidget);
    expect(find.text('Razlog otkazivanja'), findsOneWidget);
    expect(find.text('Prijava prevare'), findsOneWidget);
    expect(find.byTooltip('Zahtjev je već otkazan.'), findsOneWidget);
    expect(_lists(api), hasLength(2));
  });

  testWidgets('otkazan zadnji red zadnje stranice vraća na stranicu koja postoji', (tester) async {
    var cancelled = false;
    final api = _api(status: 'Pending');
    api.routes['GET $_path'] = (request) {
      final number = int.parse(request.url.queryParameters['page']!);
      return page(
        [if (number == 1 || !cancelled) _request(status: 'Pending')],
        totalCount: cancelled ? 10 : 11,
        page: number,
      );
    };
    api.routes['POST $_path/41/cancel'] = (_) {
      cancelled = true;
      return json(200, _request(status: 'Cancelled'));
    };
    await pumpAdminAt(tester, api, '/money-requests', session: adminSession());
    await _tap(tester, find.text('2'));
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.text('Otkaži zahtjev'));
    await tester.enterText(inDialog(find.byType(TextField)), 'Prijava prevare');
    await _tap(tester, inDialog(find.text('Otkaži zahtjev')));

    expect(_lists(api).map((query) => query['page']), ['1', '2', '2', '1']);
    expect(find.text('Nema zahtjeva za ove filtere'), findsNothing);
  });

  testWidgets('plaćen zahtjev se ne može otkazati, uz razlog', (tester) async {
    await pumpAdminAt(tester, _api(), '/money-requests', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));

    expect(find.byTooltip('Plaćen zahtjev se ne može otkazati. Povrat ide kroz poništenje transakcije.'), findsOneWidget);
    await _tap(tester, find.text('Otkaži zahtjev'));
    expect(find.byType(TorvinDialog), findsNothing);
  });

  testWidgets('zahtjev plaćen u međuvremenu: poruka u dijalogu, a zatvaranje učita novo stanje', (tester) async {
    final api = _api(status: 'Accepted');
    api.routes['POST $_path/41/cancel'] = (_) {
      api.routes['GET $_path/41'] = (_) => json(200, _request());
      return json(400, {'message': 'Zahtjev je u međuvremenu promijenjen.'});
    };
    await pumpAdminAt(tester, api, '/money-requests', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.text('Otkaži zahtjev'));
    await tester.enterText(inDialog(find.byType(TextField)), 'Prijava prevare');
    await _tap(tester, inDialog(find.text('Otkaži zahtjev')));
    expect(find.textContaining('u međuvremenu promijenjen', findRichText: true), findsOneWidget);

    await _tap(tester, inDialog(find.byTooltip('Zatvori')));
    expect(find.text('Otvori transakciju'), findsOneWidget);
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
