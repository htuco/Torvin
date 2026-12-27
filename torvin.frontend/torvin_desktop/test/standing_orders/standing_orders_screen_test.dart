import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

const _path = '/admin/standing-orders';

Map<String, dynamic> _order = {
  'id': 31,
  'userId': 5,
  'ownerFirstName': 'Amra',
  'ownerLastName': 'Hodžić',
  'sourceCardId': 9,
  'sourceCardName': 'Glavna',
  'sourceCardLast4': '4821',
  'isSourceCardActive': true,
  'currencyCode': 'BAM',
  'recipientUserId': 6,
  'recipientFirstName': 'Emir',
  'recipientLastName': 'Sarić',
  'amount': 300,
  'note': 'Stanarina',
  'frequency': 'Monthly',
  'startDate': '2026-01-05',
  'endDate': null,
  'nextExecutionAt': '2026-06-05T06:00:00Z',
  'status': 'Active',
  'createdAt': '2026-01-01T10:00:00Z',
};

Map<String, dynamic> _execution(int attempt, {bool succeeded = false}) => {
  'id': 100 + attempt,
  'scheduledFor': '2026-05-05T06:00:00Z',
  'attemptNumber': attempt,
  'status': succeeded ? 'Succeeded' : 'Failed',
  'failureReason': succeeded ? null : 'Nedovoljno sredstava na kartici.',
  'transactionId': succeeded ? 977 : null,
  'createdAt': '2026-05-05T06:0$attempt:00Z',
};

FakeApi _api({bool Function()? failExecutions, bool noExecutions = false}) => FakeApi({
  'GET $_path': (_) => page([_order]),
  'GET $_path/31': (_) => json(200, _order),
  'GET $_path/31/executions': (request) => failExecutions?.call() ?? false
      ? json(503, {'message': 'Servis nije dostupan.'})
      : page(
          noExecutions ? [] : [_execution(2, succeeded: true), _execution(1)],
          totalCount: noExecutions ? 0 : 7,
          page: int.parse(request.url.queryParameters['page']!),
          pageSize: 5,
        ),
});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista ima vlasnika i primaoca, a status i učestalost idu na server', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, '/standing-orders', session: adminSession());
    expect(find.text('Amra Hodžić'), findsOneWidget);
    expect(find.text('Emir Sarić'), findsOneWidget);
    expect(find.text('Mjesečno'), findsOneWidget);

    await _tap(tester, find.byType(DropdownButton<StandingOrderStatus?>));
    await _tap(tester, find.text('Pauziran').last);
    await _tap(tester, find.byType(DropdownButton<StandingOrderFrequency?>));
    await _tap(tester, find.text('Sedmično').last);

    expect(api.sent('GET', _path).last.url.queryParameters, {
      'page': '1',
      'pageSize': '10',
      'status': 'Paused',
      'frequency': 'Weekly',
    });
  });

  testWidgets('panel ima uslove naloga i pokušaje s razlogom neuspjeha po stranicama', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, '/standing-orders', session: adminSession(), size: const Size(1440, 900));
    await _tap(tester, find.text('Amra Hodžić'));

    expect(find.text('Glavna •••• 4821'), findsOneWidget);
    expect(find.text('Bez kraja'), findsOneWidget);
    expect(find.widgetWithText(StatusLabel, 'Uspješno'), findsOneWidget);
    expect(find.widgetWithText(StatusLabel, 'Neuspješno'), findsOneWidget);
    expect(find.text('Nedovoljno sredstava na kartici.'), findsOneWidget);
    expect(find.text('1–5 od 7'), findsOneWidget);

    await _tap(tester, find.byTooltip('Sljedeći').last);
    expect(api.sent('GET', '$_path/31/executions').last.url.queryParameters, {'page': '2', 'pageSize': '5'});
  });

  testWidgets('otkazivanje naloga traži razlog, a otkazan nalog ga pokazuje i ne može se ponovo otkazati', (tester) async {
    final api = _api();
    api.routes['POST $_path/31/cancel'] = (request) {
      final cancelled = {
        ..._order,
        'status': 'Cancelled',
        'nextExecutionAt': null,
        'cancellationReason': (jsonDecode(request.body) as Map)['reason'],
      };
      api.routes['GET $_path/31'] = (_) => json(200, cancelled);
      return json(200, cancelled);
    };
    await pumpAdminAt(tester, api, '/standing-orders', session: adminSession(), size: const Size(1440, 1100));
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.text('Otkaži nalog'));
    final confirm = find.descendant(of: find.byType(TorvinDialog), matching: find.text('Otkaži nalog'));

    await _tap(tester, confirm);
    expect(find.text(Validators.reasonRequiredMessage), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(TorvinDialog), matching: find.byType(TextField)),
      'Prijava prevare',
    );
    await _tap(tester, confirm);

    expect(jsonDecode(api.sent('POST', '$_path/31/cancel').single.body), {'reason': 'Prijava prevare'});
    expect(find.text('Trajni nalog je otkazan.'), findsOneWidget);
    expect(find.text('Prijava prevare'), findsOneWidget);
    expect(find.byTooltip('Nalog je već otkazan.'), findsOneWidget);
    expect(api.sent('GET', _path).where((r) => r.url.queryParameters['pageSize'] == '10'), hasLength(2));
  });

  testWidgets('filter ishoda ide na server i kreće od prve stranice', (tester) async {
    final api = _api();
    await pumpAdminAt(tester, api, '/standing-orders', session: adminSession(), size: const Size(1440, 1100));
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.byTooltip('Sljedeći').last);

    await _tap(tester, find.text('Neuspješni'));

    expect(api.sent('GET', '$_path/31/executions').last.url.queryParameters, {
      'page': '1',
      'pageSize': '5',
      'status': 'Failed',
    });
  });

  testWidgets('nalog bez pokušaja to kaže', (tester) async {
    await pumpAdminAt(tester, _api(noExecutions: true), '/standing-orders', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));

    expect(find.text('Nalog još nije izvršavan.'), findsOneWidget);
  });

  testWidgets('pokušaji koji se ne učitaju ne kriju nalog i mogu se ponoviti', (tester) async {
    var fail = true;
    await pumpAdminAt(
      tester,
      _api(failExecutions: () => fail),
      '/standing-orders',
      session: adminSession(),
      size: const Size(1440, 1100),
    );
    await _tap(tester, find.text('Amra Hodžić'));
    expect(find.text('Stanarina'), findsOneWidget);
    expect(find.text('Pokušaji nisu učitani'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Nedovoljno sredstava na kartici.'), findsOneWidget);
  });

  testWidgets('prazna lista i greška liste imaju svoj tekst, a ponovni pokušaj vraća i broj', (tester) async {
    var fail = true;
    final api = FakeApi({
      'GET $_path': (_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : page([]),
    });
    await pumpAdminAt(tester, api, '/standing-orders', session: adminSession());
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Još nema trajnih naloga'), findsOneWidget);
    expect(find.text('0 ukupno'), findsOneWidget);
  });

  testWidgets('s otvorenim panelom na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    await pumpAdminAt(tester, _api(), '/standing-orders', session: adminSession());
    await _tap(tester, find.text('Amra Hodžić'));
    await _tap(tester, find.byType(ThemeModeButton));

    expect(tester.takeException(), isNull);
  });
}
