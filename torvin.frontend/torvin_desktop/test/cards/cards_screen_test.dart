import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/cards/data/card_transitions.dart';
import 'package:torvin_desktop/features/cards/presentation/card_status_dialog.dart';

import '../support/fake_api.dart';

const String _path = '/admin/cards';

/// ID-evi iz odgovora servera koji se ne smiju naći na ekranu (upute §6).
const int _id = 8123;
const int _userId = 4417;

const Map<String, (int, String)> _statuses = {
  'Pending': (1, 'Na čekanju'),
  'Active': (2, 'Aktivna'),
  'Blocked': (3, 'Blokirana'),
  'Lost': (4, 'Izgubljena'),
  'Stolen': (5, 'Ukradena'),
  'Closed': (6, 'Zatvorena'),
  'Expired': (7, 'Istekla'),
};

Map<String, dynamic> _card(String status, double balance) => {
  'id': _id,
  'name': 'Glavna',
  'cardTypeId': 1,
  'cardTypeName': 'Debitna',
  'cardStatusCode': status,
  'cardStatusName': _statuses[status]!.$2,
  'currencyCode': 'BAM',
  'network': 'Visa',
  'last4Digits': '4821',
  'expiresAt': '2029-08-31',
  'balance': balance,
  'isDefault': true,
  'createdAt': '2026-01-12T09:05:00Z',
  'userFirstName': 'Amra',
  'userLastName': 'Hodžić',
  'isBlockedByAdmin': status == 'Blocked',
};

Map<String, dynamic> _transaction({required bool sent}) => {
  'id': 9001,
  'referenceNumber': 'TRV-9001',
  'amount': 55.0,
  'currencyCode': 'BAM',
  'transactionTypeCode': 'Transfer',
  'transactionTypeName': 'Interni transfer',
  'transactionStatusCode': 'Completed',
  'transactionStatusName': 'Izvršena',
  'senderUserId': sent ? _userId : 5120,
  'senderFirstName': sent ? 'Amra' : 'Džemal',
  'senderLastName': sent ? 'Hodžić' : 'Sarić',
  'senderCardId': sent ? _id : 8200,
  'receiverUserId': sent ? 5120 : _userId,
  'receiverFirstName': sent ? 'Džemal' : 'Amra',
  'receiverLastName': sent ? 'Sarić' : 'Hodžić',
  'createdAt': '2026-05-05T10:00:00Z',
};

/// Dopuna: vlasnik je i pošiljalac i primalac, a kartice pošiljaoca nema.
final Map<String, dynamic> _topUp = {
  ..._transaction(sent: true),
  'id': 9002,
  'amount': 200.5,
  'transactionTypeCode': 'TopUp',
  'transactionTypeName': 'Dopuna',
  'senderCardId': null,
  'receiverUserId': _userId,
  'receiverFirstName': 'Amra',
  'receiverLastName': 'Hodžić',
};

class _Server {
  _Server({this.status = 'Active', this.balance = 1245});

  String status;
  double balance;
  bool empty = false;
  bool failDetail = false;
  bool failStatuses = false;
  bool failedTransaction = false;
  bool toppedUp = false;
  String failedName = 'Neuspješna';
  double failedAmount = 55;
  http.Response? rejection;

  late final FakeApi api = FakeApi({
    'GET $_path': (request) {
      final size = int.parse(request.url.queryParameters['pageSize']!);
      return json(200, {
        'items': [if (size > 1 && !empty) _card(status, balance)],
        'totalCount': size == 1 ? 5396 : (empty ? 0 : 1),
        'page': 1,
        'pageSize': size,
      });
    },
    'GET $_path/$_id': (_) =>
        failDetail ? json(503, {'message': 'Servis nije dostupan.'}) : json(200, _card(status, balance)),
    'PUT $_path/$_id/status': (request) {
      if (rejection case final rejection?) {
        return rejection;
      }
      final id = (jsonDecode(request.body) as Map)['cardStatusId'];
      status = _statuses.entries.firstWhere((entry) => entry.value.$1 == id).key;
      return json(200, _card(status, balance));
    },
    'POST $_path/$_id/top-up': (request) {
      if (rejection case final rejection?) {
        return rejection;
      }
      balance += (jsonDecode(request.body) as Map)['amount'] as num;
      toppedUp = true;
      return json(201, _topUp);
    },
    'GET /admin/transactions': (request) => json(200, {
      'items': [
        if (toppedUp) _topUp,
        if (failedTransaction)
          {
            ..._transaction(sent: true),
            'amount': failedAmount,
            'transactionStatusCode': 'Failed',
            'transactionStatusName': failedName,
          }
        else ...[
          _transaction(sent: true),
          _transaction(sent: false),
        ],
      ],
      'totalCount': 7,
      'page': int.parse(request.url.queryParameters['page']!),
      'pageSize': 5,
    }),
    'GET /admin/audit-logs': (_) => json(200, {
      'items': [
        {
          'id': 7001,
          'action': 'CardBlocked',
          'entityType': 'Card',
          'actorUserFirstName': 'Admin',
          'actorUserLastName': 'Torvin',
          'oldValues': '{"Status":"Active"}',
          'newValues': '{"Status":"Blocked"}',
          'description': 'Sumnjiva aktivnost.',
          'createdAt': '2026-05-04T10:00:00Z',
        },
        {
          'id': 7002,
          'action': 'CardStatusChanged',
          'entityType': 'Card',
          'actorUserFirstName': null,
          'actorUserLastName': null,
          'oldValues': null,
          'newValues': '{"Status":"Active"}',
          'description': null,
          'createdAt': '2026-05-03T10:00:00Z',
        },
      ],
      'totalCount': 2,
      'page': 1,
      'pageSize': 5,
    }),
    'GET /card-statuses': (_) => failStatuses
        ? json(503, {'message': 'Šifarnik nije dostupan.'})
        : _reference([
            for (final MapEntry(:key, :value) in _statuses.entries) {'id': value.$1, 'code': key, 'name': value.$2},
          ]),
    'GET /card-types': (_) => _reference([
      {'id': 1, 'name': 'Debitna'},
      {'id': 2, 'name': 'Prepaid'},
    ]),
    'GET /admin/reversal-requests': (_) => pendingCount(0),
  });

  static http.Response _reference(List<Map<String, dynamic>> items) =>
      json(200, {'items': items, 'totalCount': items.length, 'page': 1, 'pageSize': 100});

  List<Map<String, String>> get lists => [
    for (final request in api.sent('GET', _path))
      if (request.url.queryParameters['pageSize'] == '10') request.url.queryParameters,
  ];

  List<http.Request> get changes => api.sent('PUT', '$_path/$_id/status');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, _Server server, {Size size = const Size(1440, 900), bool panel = true}) async {
  await pumpAdminAt(tester, server.api, '/cards', session: adminSession(), size: size);
  if (panel) {
    await _tap(tester, find.text('Amra Hodžić'));
  }
}

Finder _inDialog(Finder finder) => find.descendant(of: find.byType(TorvinDialog), matching: finder);

Future<void> _openDialog(WidgetTester tester) => _tap(tester, find.text('Promijeni status'));

Future<void> _choose(WidgetTester tester, String status) async {
  await _tap(tester, _inDialog(find.byType(DropdownButton<CardStatusResponse>)));
  await _tap(tester, find.text(status).last);
}

Future<void> _confirm(WidgetTester tester) =>
    _tap(tester, _inDialog(find.widgetWithText(FilledButton, 'Promijeni status')));

void main() {
  test('prelazi su isti kao AdminTransitions na serveru', () {
    expect(
      {for (final status in _statuses.keys) status: CardTransitions.from(status)},
      {
        'Pending': ['Closed'],
        'Active': ['Blocked', 'Lost', 'Stolen', 'Closed'],
        'Blocked': ['Active', 'Blocked', 'Lost', 'Stolen', 'Closed'],
        'Lost': ['Closed'],
        'Stolen': ['Closed'],
        'Closed': <String>[],
        'Expired': ['Closed'],
      },
    );
    // Svoju blokadu administrator nema od koga preuzeti
    expect(CardTransitions.from('Blocked', blockedByAdmin: true), ['Active', 'Lost', 'Stolen', 'Closed']);
  });

  for (final size in const [Size(1280, 800), Size(1440, 900)]) {
    testWidgets('tabela, detalji i oba taba stanu na ${size.width.toInt()}, bez ID-eva', (tester) async {
      final server = _Server(status: 'Blocked');
      await _open(tester, server, size: size);

      expect(find.text('5.396 ukupno'), findsOneWidget);
      expect(find.text('Glavna •••• 4821'), findsNWidgets(2)); // red i panel
      expect(find.text('Administrator'), findsWidgets);
      expect(find.text('−55,00 BAM'), findsOneWidget);
      expect(find.text('+55,00 BAM'), findsOneWidget);
      expect(server.api.sent('GET', '/admin/transactions').last.url.queryParameters, {
        'page': '1',
        'pageSize': '5',
        'cardId': '$_id',
      });

      expect(find.text('1–5 od 7'), findsOneWidget);
      await _tap(tester, find.byTooltip('Sljedeći'));
      expect(find.text('6–7 od 7'), findsOneWidget);

      await _tap(tester, find.text('Historija statusa'));
      expect(find.text('Aktivna → Blokirana'), findsOneWidget);
      expect(find.text('Sumnjiva aktivnost.'), findsOneWidget);
      expect(find.textContaining('Sistem · '), findsOneWidget);
      for (final id in [_id, _userId, 7001, 9001]) {
        expect(find.textContaining('$id'), findsNothing, reason: 'ID $id se ne prikazuje');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pretraga, status, tip i prijavljene idu na server', (tester) async {
    final server = _Server();
    await _open(tester, server, panel: false);

    await tester.enterText(find.byType(TextField), 'Amra Hodžić');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Svi statusi'));
    await _tap(tester, find.text('Blokirana').last);
    await _tap(tester, find.text('Svi tipovi'));
    await _tap(tester, find.text('Prepaid').last);
    expect(server.lists.last, {
      'page': '1',
      'pageSize': '10',
      'cardStatusId': '3',
      'cardTypeId': '2',
      'fts': 'Amra Hodžić',
    });

    await _tap(tester, find.text('Blokirana'));
    server.empty = true;
    await _tap(tester, find.text('Prijavljene').last);
    expect(server.lists.last['isReported'], 'true');
    expect(server.lists.last.containsKey('cardStatusId'), isFalse);

    await _tap(tester, find.text('Ukloni filtere'));
    expect(server.lists.last, {'page': '1', 'pageSize': '10'});
    expect(find.text('Još nema kartica'), findsOneWidget);
  });

  testWidgets('dijalog kaže šta status znači za novac i za blokadu vlasnika', (tester) async {
    final card = CardResponse.fromJson({..._card('Blocked', 1245), 'isBlockedByAdmin': false});
    final statuses = [
      for (final MapEntry(:key, :value) in _statuses.entries) CardStatusResponse(id: value.$1, code: key, name: value.$2),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.desktopLightTheme,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCardStatusDialog(context, card: card, statuses: statuses, onChange: (_, _) async {}),
            child: const Text('otvori'),
          ),
        ),
      ),
    );
    await _tap(tester, find.text('otvori'));

    await _choose(tester, 'Blokirana');
    expect(find.textContaining('Preuzimate blokadu koju je postavio vlasnik'), findsOneWidget);
    await _choose(tester, 'Ukradena');
    expect(find.textContaining('Vlasnik tada može prebaciti balans'), findsOneWidget);
    expect(find.textContaining('Preuzimate blokadu'), findsNothing);
  });

  testWidgets('promjena statusa traži izbor i razlog, pa mijenja red, panel i historiju', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Historija statusa'));
    await _openDialog(tester);

    await _confirm(tester);
    expect(find.text('Izaberite novi status.'), findsOneWidget);
    expect(find.text(Validators.rejectionReason('')!), findsOneWidget);
    expect(server.changes, isEmpty);

    await _choose(tester, 'Blokirana');
    expect(_inDialog(find.text('Trajni nalozi s ove kartice se pauziraju.')), findsOneWidget);
    await tester.enterText(_inDialog(find.byType(TextField)), '  Sumnja na prevaru  ');
    await _confirm(tester);

    expect(jsonDecode(server.changes.single.body), {'cardStatusId': 3, 'reason': 'Sumnja na prevaru'});
    expect(find.byType(TorvinDialog), findsNothing);
    expect(find.text('Status kartice •••• 4821 je promijenjen.'), findsOneWidget);
    expect(find.text('Blokirana'), findsNWidgets(2)); // red i panel
    expect(server.lists, hasLength(1));
    expect(server.api.sent('GET', '/admin/audit-logs'), hasLength(2));
  });

  testWidgets('kartica s balansom se ne može zatvoriti, a bez balansa može uz upozorenje', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _openDialog(tester);
    expect(find.text('Kartica s balansom se ne može zatvoriti.'), findsOneWidget);
    await _choose(tester, 'Zatvorena');
    // Onemogućena stavka ne zatvara listu, pa izbora i dalje nema
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_inDialog(find.text('Zatvorena')), findsNothing);
    await _tap(tester, _inDialog(find.byTooltip('Zatvori')));

    server.balance = 0;
    await _tap(tester, find.byTooltip('Zatvori detalje'));
    await _tap(tester, find.text('Amra Hodžić'));
    await _openDialog(tester);
    await _choose(tester, 'Zatvorena');
    expect(_inDialog(find.textContaining('ne može vratiti u upotrebu')), findsOneWidget);
  });

  testWidgets('istekla kartica se može samo zatvoriti, a sredstva se na nju ne dodaju', (tester) async {
    await _open(tester, _Server(status: 'Expired', balance: 0));

    expect(find.byTooltip('Sredstva se dodaju samo na aktivnu karticu.'), findsOneWidget);
    await _openDialog(tester);
    await _choose(tester, 'Zatvorena');
    expect(_inDialog(find.textContaining('ne može vratiti u upotrebu')), findsOneWidget);
  });

  testWidgets('zatvorena kartica ima onemogućeno dugme s razlogom', (tester) async {
    await _open(tester, _Server(status: 'Closed', balance: 0));

    expect(find.byTooltip('Zatvorena kartica ne može promijeniti status.'), findsOneWidget);
    await _openDialog(tester);
    expect(find.byType(TorvinDialog), findsNothing);
  });

  testWidgets('dopuna traži iznos i razlog, pa osvježi balans, tabelu i transakcije', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Dodaj sredstva'));
    final confirm = _inDialog(find.widgetWithText(FilledButton, 'Dodaj sredstva'));

    await _tap(tester, confirm);
    expect(find.text('Iznos je obavezan.'), findsOneWidget);
    expect(find.text(Validators.reasonRequiredMessage), findsOneWidget);
    expect(server.api.sent('POST', '$_path/$_id/top-up'), isEmpty);

    await tester.enterText(_inDialog(find.byType(TextField)).first, '200,50');
    await tester.enterText(_inDialog(find.byType(TextField)).last, '  Uplata na šalteru ');
    await _tap(tester, confirm);

    expect(
      jsonDecode(server.api.sent('POST', '$_path/$_id/top-up').single.body),
      {'amount': 200.5, 'reason': 'Uplata na šalteru'},
    );
    expect(find.byType(TorvinDialog), findsNothing);
    expect(find.text('Sredstva su dodana na karticu •••• 4821.'), findsOneWidget);
    expect(find.text('1.445,50 BAM'), findsNWidgets(2)); // red i panel
    expect(find.text('+200,50 BAM'), findsOneWidget);
    expect(find.textContaining('Administrator ·', findRichText: true), findsOneWidget);
  });

  testWidgets('dopuna koju server odbije ostaje u dijalogu', (tester) async {
    final server = _Server()..rejection = json(400, {'message': 'Kartica •••• 4821 nije aktivna.'});
    await _open(tester, server);
    await _tap(tester, find.text('Dodaj sredstva'));
    await tester.enterText(_inDialog(find.byType(TextField)).first, '10');
    await tester.enterText(_inDialog(find.byType(TextField)).last, 'Uplata na šalteru');
    await _tap(tester, _inDialog(find.widgetWithText(FilledButton, 'Dodaj sredstva')));

    expect(find.textContaining('Sredstva nisu dodana.', findRichText: true), findsOneWidget);
    expect(_inDialog(find.text('Pokušaj ponovo')), findsOneWidget);
  });

  testWidgets('dopuna bez jasnog odgovora ne nudi ponavljanje, nego ponovo čita karticu', (tester) async {
    final server = _Server()..rejection = json(503, {'message': 'Servis nije dostupan.'});
    await _open(tester, server);
    await _tap(tester, find.text('Dodaj sredstva'));
    await tester.enterText(_inDialog(find.byType(TextField)).first, '200,50');
    await tester.enterText(_inDialog(find.byType(TextField)).last, 'Uplata na šalteru');
    await _tap(tester, _inDialog(find.widgetWithText(FilledButton, 'Dodaj sredstva')));

    expect(find.textContaining('Nije poznato da li su sredstva dodana.', findRichText: true), findsOneWidget);
    expect(_inDialog(find.text('Pokušaj ponovo')), findsNothing);
    await tester.enterText(_inDialog(find.byType(TextField)).last, 'Uplata na šalteru 2');
    await tester.pumpAndSettle();
    expect(_inDialog(find.text('Dodaj sredstva')), findsNothing);

    // Server je dopunu ipak knjižio
    server
      ..balance += 200.5
      ..toppedUp = true;
    await _tap(tester, _inDialog(find.text('Zatvori i provjeri')));

    expect(find.byType(TorvinDialog), findsNothing);
    expect(server.api.sent('POST', '$_path/$_id/top-up'), hasLength(1));
    expect(find.text('1.445,50 BAM'), findsNWidgets(2));
    expect(find.text('+200,50 BAM'), findsOneWidget);
  });

  testWidgets('na karticu koja nije aktivna se ne dodaju sredstva, uz razlog', (tester) async {
    await _open(tester, _Server(status: 'Blocked'));

    expect(find.byTooltip('Sredstva se dodaju samo na aktivnu karticu.'), findsOneWidget);
    await _tap(tester, find.text('Dodaj sredstva'));
    expect(find.byType(TorvinDialog), findsNothing);
  });

  testWidgets('odbijanje servera ostaje u dijalogu, a odustajanje učita karticu ponovo', (tester) async {
    final server = _Server()..rejection = json(409, {'message': 'Karticu je u međuvremenu promijenio neko drugi.'});
    await _open(tester, server);
    await _openDialog(tester);
    await _choose(tester, 'Blokirana');
    await tester.enterText(_inDialog(find.byType(TextField)), 'Sumnja na prevaru');
    await _confirm(tester);

    expect(find.textContaining('promijenio neko drugi', findRichText: true), findsOneWidget);
    expect(_inDialog(find.text('Pokušaj ponovo')), findsOneWidget);

    server.status = 'Lost';
    await _tap(tester, _inDialog(find.byTooltip('Zatvori')));
    expect(find.text('Izgubljena'), findsNWidgets(2));
  });

  testWidgets('neuspjela transakcija nema predznak i kaže status', (tester) async {
    await _open(tester, _Server()..failedTransaction = true);

    expect(find.text('55,00 BAM'), findsOneWidget);
    expect(find.text('−55,00 BAM'), findsNothing);
    expect(find.widgetWithText(StatusLabel, 'Neuspješna'), findsOneWidget);
  });

  testWidgets('najduži naziv statusa uz najveći iznos ne prelijeva red transakcije', (tester) async {
    final name = 'Neuspješna '.padRight(50, 'x');
    await _open(
      tester,
      _Server()
        ..failedTransaction = true
        ..failedName = name
        ..failedAmount = 100000,
    );

    expect(find.text('100.000,00 BAM'), findsOneWidget);
    expect(find.widgetWithText(StatusLabel, name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('statusi koji se ne učitaju imaju poruku, a historija se oporavi na ponovni pokušaj', (tester) async {
    final server = _Server()..failStatuses = true;
    await _open(tester, server);
    expect(find.text('Statusi ili tipovi nisu učitani. Šifarnik nije dostupan.'), findsOneWidget);

    await _tap(tester, find.text('Historija statusa'));
    expect(find.text('Historija nije učitana'), findsOneWidget);
    server.failStatuses = false;
    await _tap(tester, find.descendant(of: find.byType(ErrorState), matching: find.text('Pokušaj ponovo')));
    expect(find.text('Aktivna → Blokirana'), findsOneWidget);
    expect(find.textContaining('nisu učitani'), findsNothing);
  });

  testWidgets('panel čiji se detalji ne učitaju može se zatvoriti', (tester) async {
    await _open(tester, _Server()..failDetail = true);
    expect(find.text('Detalji nisu učitani'), findsOneWidget);

    await _tap(tester, find.byTooltip('Zatvori detalje'));
    expect(find.text('Detalji nisu učitani'), findsNothing);
  });
}
