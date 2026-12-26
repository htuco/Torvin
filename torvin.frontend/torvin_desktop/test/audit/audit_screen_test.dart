import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

const _path = '/admin/audit-logs';

const _log = {
  'id': 7001,
  'action': 'CardBlocked',
  'entityType': 'Card',
  'entityId': 88812,
  'actorUserId': 1,
  'actorUserFirstName': 'Lejla',
  'actorUserLastName': 'Begić',
  'actorUserUsername': 'desktop',
  'oldValues': '{"Status":"Active"}',
  'newValues': '{"Status":"Blocked"}',
  'description': 'Sumnjiva aktivnost.',
  'correlationId': 'abc-123',
  'createdAt': '2026-05-04T10:00:00Z',
};

FakeApi _api({bool Function()? failStatuses}) => FakeApi({
  'GET $_path': (_) => page([_log]),
  'GET /card-statuses': (_) => failStatuses?.call() ?? false
      ? json(503, {'message': 'Šifarnik nije dostupan.'})
      : page([
          {'id': 1, 'code': 'Active', 'name': 'Aktivna'},
          {'id': 2, 'code': 'Blocked', 'name': 'Blokirana'},
        ]),
});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('filteri akcije, vrste zapisa i pretrage idu na server', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, '/audit', session: adminSession());
    expect(find.text('Lejla Begić'), findsOneWidget);
    expect(find.text('Kartica blokirana'), findsOneWidget);

    await _tap(tester, find.text('Sve akcije'));
    await _tap(tester, find.text('Kartica blokirana').last);
    await _tap(tester, find.text('Svi zapisi'));
    await _tap(tester, find.text('Kartica').last);
    await tester.enterText(find.byType(TextField), 'Lejla Begić');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(api.sent('GET', _path).last.url.queryParameters, {
      'page': '1',
      'pageSize': '10',
      'action': 'CardBlocked',
      'entityType': 'Card',
      'fts': 'Lejla Begić',
    });
  });

  testWidgets('panel ima nazive umjesto kodova i ne prikazuje ID-eve', (tester) async {
    await pumpAdminAt(tester, _api(), '/audit', session: adminSession());
    await _tap(tester, find.text('Lejla Begić'));

    expect(find.text('Sumnjiva aktivnost.'), findsOneWidget);
    expect(find.text('Aktivna'), findsOneWidget);
    expect(find.text('Blokirana'), findsOneWidget);
    expect(find.textContaining('88812', findRichText: true), findsNothing);
    expect(find.textContaining('abc-123', findRichText: true), findsNothing);
  });

  testWidgets('statusi kartice koji se ne učitaju imaju ponovni pokušaj', (tester) async {
    var fail = true;
    await pumpAdminAt(
      tester,
      _api(failStatuses: () => fail),
      '/audit',
      session: adminSession(),
      size: const Size(1440, 1100),
    );
    await _tap(tester, find.text('Lejla Begić'));
    expect(find.text('Promjene nisu učitane'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Blokirana'), findsOneWidget);
  });

  testWidgets('prazna lista i greška liste imaju svoj tekst, a ponovni pokušaj vraća i broj', (tester) async {
    var fail = true;
    final api = FakeApi({
      'GET $_path': (_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : page([]),
    });
    await pumpAdminAt(tester, api, '/audit', session: adminSession());
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Audit trag je prazan'), findsOneWidget);
    expect(find.text('0 ukupno'), findsOneWidget);
  });

  testWidgets('s otvorenim panelom na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    await pumpAdminAt(tester, _api(), '/audit', session: adminSession());
    await _tap(tester, find.text('Lejla Begić'));
    await _tap(tester, find.byType(ThemeModeButton));

    expect(tester.takeException(), isNull);
  });
}
