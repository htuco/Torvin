import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/reversals/data/reversal_providers.dart';

import '../support/fake_api.dart';

const String _path = '/admin/reversal-requests';

/// ID-evi iz odgovora servera koji se ne smiju naći na ekranu (upute §6).
const int _id = 6215;
const int _transactionId = 9381;
const int _userId = 4417;
const int _correctiveId = 9902;

Map<String, dynamic> _request({int id = _id, String status = 'Pending', String? decisionReason}) => {
  'id': id,
  'transactionId': _transactionId,
  'transactionReferenceNumber': 'TRV-20261205-0042',
  'amount': 45.5,
  'currencyCode': 'BAM',
  'requestedByUserId': _userId,
  'requestedByFirstName': 'Amra',
  'requestedByLastName': 'Hodžić',
  'reason': 'Pogrešan primalac, poslala sam dvaput.',
  'status': status,
  'decisionReason': decisionReason,
  'createdAt': '2026-12-05T09:30:00Z',
  'decidedAt': status == 'Pending' ? null : '2026-12-06T10:00:00Z',
  'correctiveTransactionId': status == 'Approved' ? _correctiveId : null,
};

Map<String, dynamic> _detail(Map<String, dynamic> request) => {
  'request': request,
  'originalTransaction': {
    'id': _transactionId,
    'referenceNumber': request['transactionReferenceNumber'],
    'amount': 45.5,
    'currencyCode': 'BAM',
    'transactionTypeCode': 'Transfer',
    'transactionTypeName': 'Transfer',
    'transactionStatusCode': 'Completed',
    'transactionStatusName': 'Završena',
    'note': null,
    'senderUserId': _userId,
    'senderFirstName': 'Amra',
    'senderLastName': 'Hodžić',
    'senderCardLast4': '4821',
    'receiverUserId': 5120,
    'receiverFirstName': 'Marko',
    'receiverLastName': 'Petrović',
    'receiverCardLast4': '0937',
    'createdAt': '2026-12-05T08:00:00Z',
  },
  'correctiveTransactionReferenceNumber': request['status'] == 'Approved' ? 'TRV-20261206-99' : null,
  'decidedByFirstName': request['status'] == 'Pending' ? null : 'Admin',
  'decidedByLastName': request['status'] == 'Pending' ? null : 'Torvin',
};

http.Response _page(List<Map<String, dynamic>> items, {int? totalCount, int page = 1}) =>
    json(200, {'items': items, 'totalCount': totalCount ?? items.length, 'page': page, 'pageSize': 10});

/// Server s jednim zahtjevom na čekanju: lista, badge (`pageSize=1`), detalji i odluke. `pending` je broj za badge,
/// a odluka ga smanjuje.
class _Server {
  int pending = 4;
  http.Response Function(http.Request request)? approve;
  http.Response Function(http.Request request)? reject;

  late final FakeApi api = FakeApi({
    'GET $_path': (request) =>
        request.url.queryParameters['pageSize'] == '1' ? pendingCount(pending) : _page([_request()]),
    'GET $_path/$_id': (_) => json(200, _detail(_request())),
    'POST $_path/$_id/approve': (request) => approve!(request),
    'POST $_path/$_id/reject': (request) => reject!(request),
  });
}

Future<void> _openDetails(WidgetTester tester) async {
  await tester.tap(find.text('Amra Hodžić'));
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());

Finder _inDialog(String text) => find.descendant(of: find.byType(TorvinDialog), matching: find.text(text));

void main() {
  testWidgets('tabela prikazuje zahtjeve na čekanju, a red otvara detalje bez ID-eva', (tester) async {
    final server = _Server();
    await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());

    expect(find.text('Poništenja'), findsNWidgets(2)); // stavka menija i naslov
    expect(find.text('4 na čekanju'), findsOneWidget);
    final list = server.api.sent('GET', _path).where((r) => r.url.queryParameters['pageSize'] == '10').single;
    expect(list.url.queryParameters, containsPair('status', 'Pending'));
    expect(list.url.queryParameters, containsPair('page', '1'));

    await _openDetails(tester);

    expect(find.text('Zahtjev za poništenje'), findsOneWidget);
    expect(find.text('Pogrešan primalac, poslala sam dvaput.'), findsOneWidget);
    expect(find.text('Amra Hodžić · •••• 4821'), findsOneWidget);
    expect(find.text('Marko Petrović · •••• 0937'), findsOneWidget);
    expect(find.text('Odobri'), findsOneWidget);
    expect(find.text('Odbij'), findsOneWidget);
    for (final id in [_id, _transactionId, _userId, 5120]) {
      expect(find.textContaining('$id'), findsNothing, reason: 'ID $id se ne prikazuje');
    }
    // Panel detalja na najužem prozoru (1280) ne smije preliti tabelu
    expect(tester.takeException(), isNull);
  });

  testWidgets('odbijanje bez obrazloženja ne šalje zahtjev i pokazuje grešku ispod polja', (tester) async {
    final server = _Server();
    await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());
    await _openDetails(tester);

    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();
    expect(find.text('Odbiti zahtjev za 45,50 BAM?'), findsOneWidget);

    await tester.tap(_inDialog('Odbij'));
    await tester.pumpAndSettle();

    expect(find.text(Validators.reversalDecisionReasonRequiredMessage), findsOneWidget);
    expect(server.api.sent('POST', '$_path/$_id/reject'), isEmpty);
    expect(find.byType(TorvinDialog), findsOneWidget);
  });

  testWidgets('greška servera za obrazloženje stoji ispod polja', (tester) async {
    final server = _Server()
      ..reject = (_) => json(400, {
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'reason': ['Obrazloženje mora imati 5–500 znakova.'],
        },
      });
    await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());
    await _openDetails(tester);
    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(of: find.byType(TorvinDialog), matching: find.byType(TextField)),
      'Primalac je potvrdio isporuku.',
    );
    await tester.tap(_inDialog('Odbij'));
    await tester.pumpAndSettle();

    final sent = server.api.sent('POST', '$_path/$_id/reject').single;
    expect(jsonDecode(sent.body), {'reason': 'Primalac je potvrdio isporuku.'});
    expect(find.text('Obrazloženje mora imati 5–500 znakova.'), findsOneWidget);
    expect(find.byType(TorvinDialog), findsOneWidget);
  });

  testWidgets('odbijanje s obrazloženjem mijenja status na mjestu i pokazuje obrazloženje', (tester) async {
    final server = _Server();
    server.reject = (_) {
      server.pending = 3;
      return json(200, _detail(_request(status: 'Rejected', decisionReason: 'Primalac je potvrdio isporuku.')));
    };
    await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());
    await _openDetails(tester);
    await tester.tap(find.text('Odbij'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(of: find.byType(TorvinDialog), matching: find.byType(TextField)),
      'Primalac je potvrdio isporuku.',
    );
    await tester.tap(_inDialog('Odbij'));
    await tester.pumpAndSettle();

    expect(find.byType(TorvinDialog), findsNothing);
    expect(find.text('Zahtjev za 45,50 BAM je odbijen. Podnosilac: Amra Hodžić.'), findsOneWidget);
    expect(find.text('Odbijen'), findsNWidgets(2)); // red tabele i panel
    expect(find.text('Primalac je potvrdio isporuku.'), findsOneWidget);
    expect(find.text('3 na čekanju'), findsOneWidget);
  });

  testWidgets('odobravanje mijenja red i detalje na mjestu, sakriva akcije i smanjuje badge', (tester) async {
    final server = _Server();
    server.approve = (_) {
      server.pending = 3;
      return json(200, _detail(_request(status: 'Approved')));
    };
    await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());
    expect(find.text('4'), findsOneWidget);
    await _openDetails(tester);

    await tester.tap(find.text('Odobri'));
    await tester.pumpAndSettle();
    expect(find.text('Odobriti poništenje 45,50 BAM?'), findsOneWidget);
    expect(find.textContaining('Marko Petrović · •••• 0937 → Amra Hodžić · •••• 4821'), findsOneWidget);

    await tester.tap(_inDialog('Odobri'));
    await tester.pumpAndSettle();

    expect(server.api.sent('POST', '$_path/$_id/approve'), hasLength(1));
    expect(find.text('Poništenje 45,50 BAM je odobreno. Podnosilac: Amra Hodžić.'), findsOneWidget);
    // Red ostaje na listi "Na čekanju" s novim statusom, a nestaje tek pri sljedećem učitavanju
    expect(find.text('Odobren'), findsNWidgets(2));
    // Akcije ostaju vidljive, ali onemogućene, s objašnjenjem u tooltipu
    expect(tester.widget<ButtonStyleButton>(_button('Odobri')).onPressed, isNull);
    expect(tester.widget<ButtonStyleButton>(_button('Odbij')).onPressed, isNull);
    expect(find.byTooltip('O zahtjevu je već odlučeno.'), findsOneWidget);
    expect(find.text('TRV-20261206-99'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('$_correctiveId'), findsNothing);
    // Lista se ne učitava ponovo
    expect(server.api.sent('GET', _path).where((r) => r.url.queryParameters['pageSize'] == '10'), hasLength(1));
  });

  testWidgets('greška odobravanja stoji u dijalogu, a odustajanje ponovo učita detalje i listu', (tester) async {
    final server = _Server()
      ..approve = (_) => json(409, {'message': 'Primalac nema dovoljno sredstava na kartici •••• 0937.'});
    await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());
    await _openDetails(tester);
    await tester.tap(find.text('Odobri'));
    await tester.pumpAndSettle();

    await tester.tap(_inDialog('Odobri'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Odobravanje nije uspjelo. Primalac nema dovoljno sredstava', findRichText: true),
      findsOneWidget,
    );
    expect(_inDialog('Pokušaj ponovo'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori').last);
    await tester.pumpAndSettle();

    expect(find.byType(TorvinDialog), findsNothing);
    expect(server.api.sent('GET', '$_path/$_id'), hasLength(2));
    expect(server.api.sent('GET', _path).where((r) => r.url.queryParameters['pageSize'] == '10'), hasLength(2));
  });

  testWidgets('bez zahtjeva na čekanju prikazuje prazno stanje', (tester) async {
    final api = FakeApi({
      'GET $_path': (request) => request.url.queryParameters['pageSize'] == '1' ? pendingCount(0) : _page([]),
    });
    await pumpAdminAt(tester, api, '/reversals', session: adminSession());

    expect(find.text('Nema zahtjeva na čekanju'), findsOneWidget);
    expect(find.text('Ukloni filtere'), findsNothing);
  });

  testWidgets('greška liste prikazuje poruku servera i ponovni pokušaj', (tester) async {
    var fail = true;
    final api = FakeApi({
      'GET $_path': (request) => request.url.queryParameters['pageSize'] == '1'
          ? pendingCount(1)
          : (fail ? json(500, {'message': 'Server trenutno nije dostupan.'}) : _page([_request()])),
    });
    await pumpAdminAt(tester, api, '/reversals', session: adminSession());

    expect(find.text('Lista nije učitana'), findsOneWidget);
    expect(find.text('Server trenutno nije dostupan.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(find.text('Amra Hodžić'), findsOneWidget);
  });

  testWidgets('stranica i status idu na server, a promjena statusa vraća na prvu stranicu', (tester) async {
    final api = FakeApi({
      'GET $_path': (request) {
        final query = request.url.queryParameters;
        if (query['pageSize'] == '1') {
          return pendingCount(25);
        }
        final page = int.parse(query['page']!);
        return _page([_request(id: page)], totalCount: 25, page: page);
      },
    });
    await pumpAdminAt(tester, api, '/reversals', session: adminSession());
    expect(find.text('Prikazano 1–10 od 25'), findsOneWidget);

    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    var last = api.sent('GET', _path).last.url.queryParameters;
    expect(last, containsPair('page', '2'));
    expect(find.text('Prikazano 11–20 od 25'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<ReversalRequestStatus?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Svi statusi').last);
    await tester.pumpAndSettle();

    last = api.sent('GET', _path).last.url.queryParameters;
    expect(last, containsPair('page', '1'));
    expect(last.containsKey('status'), isFalse);
  });

  testWidgets('filter bez rezultata nudi uklanjanje filtera', (tester) async {
    final api = FakeApi({
      'GET $_path': (request) {
        final query = request.url.queryParameters;
        if (query['pageSize'] == '1') {
          return pendingCount(0);
        }
        return _page(query.containsKey('fts') ? [] : [_request(status: 'Approved')]);
      },
    });
    await pumpAdminAt(tester, api, '/reversals', session: adminSession());

    await tester.enterText(find.byType(TextField), 'nema');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(api.sent('GET', _path).last.url.queryParameters, containsPair('fts', 'nema'));
    expect(find.text('Nema zahtjeva za ove filtere'), findsOneWidget);

    await tester.tap(find.text('Ukloni filtere'));
    await tester.pumpAndSettle();

    final last = api.sent('GET', _path).last.url.queryParameters;
    expect(last.containsKey('fts'), isFalse);
    expect(last.containsKey('status'), isFalse);
    expect(find.text('Svi statusi'), findsOneWidget);
    expect(find.text('Odobren'), findsOneWidget);
  });

  testWidgets('novi zahtjev na čekanju ponovo učita tabelu', (tester) async {
    final server = _Server();
    final container = await pumpAdminAt(tester, server.api, '/reversals', session: adminSession());
    List<http.Request> listRequests() =>
        server.api.sent('GET', _path).where((r) => r.url.queryParameters['pageSize'] == '10').toList();
    expect(listRequests(), hasLength(1));

    server.pending = 5;
    await container.read(pendingReversalsPollerProvider.notifier).refresh();
    await tester.pumpAndSettle();

    expect(find.text('5 na čekanju'), findsOneWidget);
    expect(listRequests(), hasLength(2));
  });
}
