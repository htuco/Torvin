import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';

import 'package:torvin_desktop/features/users/presentation/users_screen.dart';

import '../support/fake_api.dart';

const String _path = '/admin/users';

/// ID-evi iz odgovora servera koji se ne smiju naći na ekranu (upute §6).
const int _id = 4417;
const int _cardId = 8123;

Map<String, dynamic> _user({String status = 'Active'}) => {
  'id': _id,
  'firstName': 'Amra',
  'lastName': 'Hodžić',
  'username': 'amra',
  'email': 'amra.hodzic@mail.ba',
  'phoneNumber': '+387 61 234 567',
  'status': status,
  'cardCount': 1,
  'createdAt': '2026-01-12T09:00:00Z',
  'lastLoginAt': null,
};

Map<String, dynamic> _detail(Map<String, dynamic> user) => {
  'user': user,
  'balances': [
    {'currencyCode': 'BAM', 'total': 1245.0},
    {'currencyCode': 'EUR', 'total': 80.0},
  ],
  'cards': [
    {
      'id': _cardId,
      'name': 'Glavna',
      'cardTypeId': 1,
      'cardTypeName': 'Debitna',
      'cardStatusCode': user['status'] == 'Blocked' ? 'Blocked' : 'Active',
      'cardStatusName': user['status'] == 'Blocked' ? 'Blokirana' : 'Aktivna',
      'currencyCode': 'BAM',
      'network': 'Visa',
      'last4Digits': '4821',
      'expiresAt': '2029-08-31',
      'balance': 1245.0,
      'isDefault': true,
      'createdAt': '2026-01-12T09:05:00Z',
      'userFirstName': 'Amra',
      'userLastName': 'Hodžić',
      'isBlockedByAdmin': user['status'] == 'Blocked',
    },
  ],
  'recentTransactions': [
    for (var i = 0; i < 5; i++)
      {
        'id': 900 + i,
        'referenceNumber': 'TRV-${900 + i}',
        'amount': 55.0,
        'currencyCode': 'BAM',
        'transactionTypeCode': 'Transfer',
        'transactionTypeName': 'Interni transfer',
        'transactionStatusCode': 'Completed',
        'transactionStatusName': 'Izvršena',
        'transactionCategoryName': null,
        'note': null,
        'senderUserId': i.isEven ? _id : 5120,
        'senderFirstName': i.isEven ? 'Amra' : 'Džemal',
        'senderLastName': i.isEven ? 'Hodžić' : 'Sarić',
        'senderCardId': null,
        'senderCardLast4': null,
        'receiverUserId': i.isEven ? 5120 : _id,
        'receiverFirstName': i.isEven ? 'Džemal' : 'Amra',
        'receiverLastName': i.isEven ? 'Sarić' : 'Hodžić',
        'receiverCardId': null,
        'receiverCardLast4': null,
        'anomalyScore': null,
        'createdAt': '2026-05-0${5 - i}T10:00:00Z',
      },
  ],
};

http.Response _page(List<Map<String, dynamic>> items) =>
    json(200, {'items': items, 'totalCount': items.length, 'page': 1, 'pageSize': 10});

/// Server s jednim korisnikom: lista, brojevi za zaglavlje (`pageSize=1`), detalj i akcije.
class _Server {
  _Server({this.status = 'Active'});

  String status;
  List<Map<String, dynamic>>? items;
  http.Response Function(http.Request request)? block;

  late final FakeApi api = FakeApi({
    'GET $_path': (request) {
      final query = request.url.queryParameters;
      if (query['pageSize'] == '1') {
        return json(200, {
          'items': [],
          'totalCount': query['status'] == 'Active' ? 3341 : 3482,
          'page': 1,
          'pageSize': 1,
        });
      }
      return _page(items ?? [_user(status: status)]);
    },
    'GET $_path/$_id': (_) => json(200, _detail(_user(status: status))),
    'POST $_path/$_id/block': (request) => block!(request),
    'POST $_path/$_id/activate': (_) {
      status = 'Active';
      return json(200, _detail(_user()));
    },
    'GET /admin/reversal-requests': (_) => pendingCount(0),
  });

  List<http.Request> listRequests() => [
    for (final request in api.sent('GET', _path))
      if (request.url.queryParameters['pageSize'] == '10') request,
  ];
}

Future<void> _open(WidgetTester tester, _Server server) async {
  await pumpAdminAt(tester, server.api, '/users', session: adminSession(), size: const Size(1440, 900));
  await tester.tap(find.text('Amra Hodžić'));
  await tester.pumpAndSettle();
}

Finder _inDialog(String text) => find.descendant(of: find.byType(TorvinDialog), matching: find.text(text));

void main() {
  test('zaglavlje mijenja oblik riječi po broju (2d)', () {
    expect(UsersScreen.countLabel(3482, 3341), '3.482 registrovana · 3.341 aktivan');
    expect(UsersScreen.countLabel(1, 0), '1 registrovan · 0 aktivnih');
    expect(UsersScreen.countLabel(12, 11), '12 registrovanih · 11 aktivnih');
    expect(UsersScreen.countLabel(25, 21), '25 registrovanih · 21 aktivan');
  });

  testWidgets('tabela s brojevima u zaglavlju, a red otvara profil bez ID-eva', (tester) async {
    final server = _Server();
    await _open(tester, server);

    expect(find.text('3.482 registrovana · 3.341 aktivan'), findsOneWidget);
    expect(server.listRequests().first.url.queryParameters, containsPair('page', '1'));
    expect(find.text('AH'), findsNWidgets(2)); // avatar u redu i u panelu
    expect(find.text('amra.hodzic@mail.ba'), findsNWidgets(2));
    expect(find.text('Aktivan'), findsNWidgets(2));
    expect(find.text('Nikad'), findsOneWidget);
    expect(find.text('1.245,00 BAM\n80,00 EUR'), findsOneWidget); // svaka valuta u svom redu
    expect(find.text('Kartice (1)'), findsOneWidget);
    expect(find.text('Glavna •••• 4821'), findsOneWidget);
    expect(find.text('VISA · ističe 08/29'), findsOneWidget);
    // Ispod kartica su 3 zadnje transakcije, a tab "Transakcije" ima svih 5
    expect(find.text('Posljednje transakcije'), findsOneWidget);
    expect(find.text('−55,00 BAM'), findsNWidgets(2));
    expect(find.text('+55,00 BAM'), findsOneWidget);

    await tester.tap(find.text('Transakcije').last);
    await tester.pumpAndSettle();
    expect(find.text('−55,00 BAM'), findsNWidgets(3));
    expect(find.text('+55,00 BAM'), findsNWidgets(2));

    for (final id in [_id, _cardId]) {
      expect(find.textContaining('$id'), findsNothing, reason: 'ID $id se ne prikazuje');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('dopuna je u profilu priliv od administratora, iako je korisnik upisan kao pošiljalac', (tester) async {
    final server = _Server();
    final detail = _detail(_user());
    final topUp = {
      ...(detail['recentTransactions'] as List).first as Map<String, dynamic>,
      'transactionTypeCode': 'TopUp',
      'receiverUserId': _id,
    };
    server.api.routes['GET $_path/$_id'] = (_) => json(200, {...detail, 'recentTransactions': [topUp]});
    await _open(tester, server);

    expect(find.text('+55,00 BAM'), findsOneWidget);
    expect(find.textContaining('Administrator ·', findRichText: true), findsOneWidget);
  });

  testWidgets('korisnik s profilnom slikom ima sliku umjesto inicijala', (tester) async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final api = FakeApi({
      'GET $_path': (_) => _page([
        {..._user(), 'photoUrl': '$_path/$_id/photo?v=1'},
      ]),
      'GET $_path/$_id/photo': (_) => http.Response.bytes(png, 200, headers: {'content-type': 'image/png'}),
      'GET /admin/reversal-requests': (_) => pendingCount(0),
    });
    await pumpAdminAt(tester, api, '/users', session: adminSession());

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('AH'), findsNothing);
  });

  testWidgets('panel čiji se detalji ne učitaju može se zatvoriti', (tester) async {
    final server = _Server();
    server.api.routes['GET $_path/$_id'] = (_) => json(503, {'message': 'Servis nije dostupan.'});
    await _open(tester, server);
    expect(find.text('Detalji nisu učitani'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori detalje'));
    await tester.pumpAndSettle();
    expect(find.text('Detalji nisu učitani'), findsNothing);
  });

  testWidgets('pretraga i status idu na server i vraćaju prvu stranicu', (tester) async {
    final server = _Server();
    await pumpAdminAt(tester, server.api, '/users', session: adminSession(), size: const Size(1440, 900));

    await tester.enterText(find.byType(TextField), 'amra');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(server.listRequests().last.url.queryParameters, containsPair('fts', 'amra'));

    await tester.tap(find.text('Svi statusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blokirani').last);
    await tester.pumpAndSettle();

    final query = server.listRequests().last.url.queryParameters;
    expect(query, containsPair('status', 'Blocked'));
    expect(query, containsPair('fts', 'amra'));
    expect(query, containsPair('page', '1'));
  });

  testWidgets('pretraga bez rezultata nudi uklanjanje filtera (2e)', (tester) async {
    final server = _Server()..items = [];
    await pumpAdminAt(tester, server.api, '/users', session: adminSession(), size: const Size(1440, 900));
    expect(find.text('Još nema korisnika'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nedim.ka');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Nema korisnika za ovu pretragu'), findsOneWidget);

    await tester.tap(find.text('Ukloni filtere'));
    await tester.pumpAndSettle();
    expect(server.listRequests().last.url.queryParameters.containsKey('fts'), isFalse);
    expect(find.text('Još nema korisnika'), findsOneWidget);
  });

  testWidgets('greška liste pokazuje poruku servera i ponovni pokušaj', (tester) async {
    var fail = true;
    final api = FakeApi({
      'GET $_path': (_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : _page([_user()]),
      'GET /admin/reversal-requests': (_) => pendingCount(0),
    });
    await pumpAdminAt(tester, api, '/users', session: adminSession(), size: const Size(1440, 900));
    expect(find.text('Lista nije učitana'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(find.text('Amra Hodžić'), findsOneWidget);
  });

  testWidgets('blokiranje bez razloga ne šalje zahtjev i pokazuje grešku ispod polja', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    expect(find.text('Blokirati korisnika Amra Hodžić?'), findsOneWidget);

    await tester.tap(_inDialog('Blokiraj'));
    await tester.pumpAndSettle();

    expect(find.text(Validators.reasonRequiredMessage), findsOneWidget);
    expect(server.api.sent('POST', '$_path/$_id/block'), isEmpty);
  });

  testWidgets('blokiranje s razlogom mijenja status na mjestu i nudi aktivaciju', (tester) async {
    final server = _Server()..block = (request) => json(200, _detail(_user(status: 'Blocked')));
    await _open(tester, server);

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(TorvinDialog), matching: find.byType(TextField)),
      'Sumnja na neovlašteni pristup',
    );
    await tester.tap(_inDialog('Blokiraj'));
    await tester.pumpAndSettle();

    final sent = server.api.sent('POST', '$_path/$_id/block').single;
    expect(jsonDecode(sent.body), {'reason': 'Sumnja na neovlašteni pristup'});
    expect(find.byType(TorvinDialog), findsNothing);
    expect(find.text('Korisnik Amra Hodžić je blokiran.'), findsOneWidget);
    expect(find.text('Blokiran'), findsNWidgets(2)); // red tabele i panel
    expect(find.text('Aktiviraj'), findsOneWidget);
    expect(find.text('Blokiraj'), findsNothing);
  });

  testWidgets('greška blokiranja stoji u dijalogu, a odustajanje ponovo učita detalje (2f)', (tester) async {
    final server = _Server()..block = (_) => json(400, {'message': 'Korisnik je već blokiran.'});
    await _open(tester, server);
    final detailLoads = server.api.sent('GET', '$_path/$_id').length;

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(TorvinDialog), matching: find.byType(TextField)),
      'Sumnja na neovlašteni pristup',
    );
    await tester.tap(_inDialog('Blokiraj'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Blokiranje nije uspjelo.'), findsOneWidget);
    expect(find.textContaining('Korisnik je već blokiran.'), findsOneWidget);
    expect(_inDialog('Pokušaj ponovo'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori').last);
    await tester.pumpAndSettle();
    expect(server.api.sent('GET', '$_path/$_id').length, detailLoads + 1);
  });

  testWidgets('aktivacija traži potvrdu i vraća status Aktivan', (tester) async {
    final server = _Server(status: 'Blocked');
    await _open(tester, server);

    await tester.tap(find.text('Aktiviraj'));
    await tester.pumpAndSettle();
    expect(find.text('Aktivirati korisnika Amra Hodžić?'), findsOneWidget);

    await tester.tap(_inDialog('Aktiviraj'));
    await tester.pumpAndSettle();

    expect(server.api.sent('POST', '$_path/$_id/activate'), hasLength(1));
    expect(find.text('Korisnik Amra Hodžić je aktiviran.'), findsOneWidget);
    expect(find.text('Aktivan'), findsNWidgets(2));
    expect(find.text('Blokiraj'), findsOneWidget);
  });

  testWidgets('ekran s otvorenim panelom na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    final server = _Server(status: 'Unverified');
    await pumpAdminAt(tester, server.api, '/users', session: adminSession());
    await tester.tap(find.text('Amra Hodžić'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ThemeModeButton));
    await tester.pumpAndSettle();

    expect(find.text('Neverifikovan'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
