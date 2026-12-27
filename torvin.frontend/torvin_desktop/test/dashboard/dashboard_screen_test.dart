import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/dashboard/presentation/dashboard_screen.dart';
import 'package:torvin_desktop/features/dashboard/presentation/volume_chart.dart';

import '../support/fake_api.dart';

const String _path = '/admin/dashboard';

Map<String, dynamic> _transaction(int id, {String status = 'Completed', String statusName = 'Izvršena'}) => {
  'id': id,
  'referenceNumber': 'TRV-$id',
  'amount': 500,
  'currencyCode': 'BAM',
  'transactionTypeCode': 'Transfer',
  'transactionTypeName': 'Interni transfer',
  'transactionStatusCode': status,
  'transactionStatusName': statusName,
  'transactionCategoryName': null,
  'note': null,
  'senderUserId': 4417,
  'senderFirstName': 'Ana',
  'senderLastName': 'Kapić',
  'senderCardId': 12,
  'senderCardLast4': '4821',
  'receiverUserId': 5120,
  'receiverFirstName': 'Amra',
  'receiverLastName': 'Hodžić',
  'receiverCardId': 13,
  'receiverCardLast4': '0937',
  'anomalyScore': null,
  'createdAt': '2026-05-05T12:22:00Z',
};

Map<String, dynamic> _dashboard({
  String range = 'Last30Days',
  int transactionCount = 184390,
  int transactionsYesterday = 380,
  double previousTurnover = 1325000,
  List<Map<String, dynamic>> otherCurrencies = const [],
}) => {
  'range': range,
  'periodFrom': '2026-04-06',
  'periodTo': '2026-05-05',
  'userCount': 3482,
  'newUsersThisMonth': 128,
  'activeCardCount': 5127,
  'blockedCardCount': 269,
  'transactionsToday': 412,
  'transactionsYesterday': transactionsYesterday,
  'transactionCount': transactionCount,
  'firstTransactionAt': transactionCount == 0 ? null : '2026-01-12T08:00:00Z',
  'turnoverCurrencyCode': 'BAM',
  'turnover': transactionCount == 0 ? 0 : 1284560.40,
  'previousTurnover': previousTurnover,
  'otherCurrencyTurnover': otherCurrencies,
  'volume': [
    {'date': '2026-05-04', 'amount': 57180.0, 'count': 409},
    {'date': '2026-05-05', 'amount': 12000.0, 'count': 98},
  ],
  'recentTransactions': transactionCount == 0 ? [] : [for (var id = 1; id <= 5; id++) _transaction(id)],
  'pendingReversalCount': 4,
  'unverifiedUserCount': 23,
  'reportedCardCount': 2,
};

FakeApi _api(http.Response Function(http.Request request) dashboard) =>
    FakeApi({'GET $_path': dashboard, 'GET /admin/reversal-requests': (_) => pendingCount(4)});

void main() {
  testWidgets('KPI kartice, red čekanja i 4 posljednje transakcije iz jednog poziva', (tester) async {
    final api = _api((_) => json(200, _dashboard()));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    expect(api.sent('GET', _path).single.url.queryParameters, {'range': 'Last30Days'});
    expect(find.text('3.482'), findsOneWidget);
    expect(find.text('+128 ovaj mjesec'), findsOneWidget);
    expect(find.text('269 blokiranih'), findsOneWidget);
    expect(find.text('+8,4 % u odnosu na jučer'), findsOneWidget);
    expect(find.text('od 12.01.2026'), findsOneWidget);
    expect(find.text('Promet · 30 dana'), findsOneWidget);
    expect(find.textContaining('1,28 mil.'), findsOneWidget);
    expect(find.text('−3,1 % u odnosu na prethodnih 30 dana'), findsOneWidget);
    expect(find.text('Volumen transakcija'), findsOneWidget);
    expect(find.text('Zahtjevi za poništenje'), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    expect(find.text('Izgubljene ili ukradene'), findsOneWidget);
    // Server vraća 5, a dashboard prikazuje 4 reda kao 2a
    expect(find.text('Interni transfer'), findsNWidgets(DashboardScreen.recentTransactionRows));
    expect(find.byType(VolumeChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('napomena bez jučerašnjih transakcija nema procenat', (tester) async {
    final api = _api((_) => json(200, _dashboard(transactionsYesterday: 0, previousTurnover: 0)));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    expect(find.text('Jučer: 0'), findsOneWidget);
    expect(find.textContaining('u odnosu na prethodnih'), findsNothing);
  });

  testWidgets('promet ostalih valuta je napomena ispod KPI kartica', (tester) async {
    final api = _api(
      (_) => json(
        200,
        _dashboard(
          otherCurrencies: [
            {'currencyCode': 'EUR', 'total': 120.0},
          ],
        ),
      ),
    );
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    // Ostale valute su u napomeni KPI kartice prometa
    expect(find.textContaining('+ 120,00 EUR'), findsOneWidget);
  });

  testWidgets('prekidač perioda šalje novi period', (tester) async {
    final api = _api((request) => json(200, _dashboard(range: request.url.queryParameters['range']!)));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    await tester.tap(find.text('7 dana'));
    await tester.pumpAndSettle();

    expect(api.sent('GET', _path).last.url.queryParameters, {'range': 'Last7Days'});
    expect(find.text('Volumen transakcija'), findsOneWidget);
    expect(find.text('Promet · 7 dana'), findsOneWidget);
  });

  testWidgets('"PDF izvještaj" otvara Izvještaje', (tester) async {
    final api = _api((_) => json(200, _dashboard()));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    await tester.tap(find.text('PDF izvještaj'));
    await tester.pumpAndSettle();
    expect(find.text('Preuzmi PDF'), findsOneWidget);
  });

  testWidgets('sistem bez prometa pokazuje prazno stanje (2b) bez prekidača', (tester) async {
    final api = _api((_) => json(200, _dashboard(transactionCount: 0)));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    expect(find.text('Još nema prometa'), findsOneWidget);
    expect(find.text('Još nema podataka'), findsNWidgets(5));
    expect(find.text('7 dana'), findsNothing);
    expect(find.byType(VolumeChart), findsNothing);

    await tester.tap(find.text('Otvori Korisnike'));
    await tester.pumpAndSettle();
    expect(find.text('Korisnici'), findsWidgets);
  });

  testWidgets('"Podesi ref. podatke" iz praznog stanja (2b) otvara Referentne podatke', (tester) async {
    final api = _api((_) => json(200, _dashboard(transactionCount: 0)));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    await tester.tap(find.text('Podesi ref. podatke'));
    await tester.pumpAndSettle();
    expect(find.text('Referentni podaci'), findsOneWidget);
  });

  testWidgets('greška pokazuje poruku servera i ponovni pokušaj', (tester) async {
    var fail = true;
    final api = _api((_) => fail ? json(503, {'message': 'Servis nije dostupan.'}) : json(200, _dashboard()));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    expect(find.text('Dashboard nije učitan'), findsOneWidget);
    expect(find.text('PDF izvještaj'), findsNothing);
    expect(find.text('Servis nije dostupan.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();

    expect(find.text('3.482'), findsOneWidget);
  });

  testWidgets('"Neverifikovani korisnici" otvara Korisnike s tim filterom', (tester) async {
    final api = FakeApi({
      'GET $_path': (_) => json(200, _dashboard()),
      'GET /admin/reversal-requests': (_) => pendingCount(4),
      'GET /admin/users': (_) => json(200, {'items': [], 'totalCount': 0, 'page': 1, 'pageSize': 10}),
    });
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    await tester.tap(find.text('Neverifikovani korisnici'));
    await tester.pumpAndSettle();

    final list = api.sent('GET', '/admin/users').where((request) => request.url.queryParameters['pageSize'] == '10');
    expect(list.single.url.queryParameters, containsPair('status', 'Unverified'));
    expect(find.text('Neverifikovani'), findsOneWidget); // izabran u padajućoj listi statusa
  });

  for (final (how, back) in [
    ('"Nazad"', find.text('Nazad')),
    ('meni', find.descendant(of: find.byType(InkWell), matching: find.text('Dashboard'))),
  ]) {
    testWidgets('povratak na Dashboard ($how) ponovo učita brojeve', (tester) async {
      final api = _api((_) => json(200, _dashboard()));
      await pumpAdminAt(tester, api, '/dashboard', session: adminSession());
      expect(api.sent('GET', _path), hasLength(1));

      await tester.tap(find.text('PDF izvještaj'));
      await tester.pumpAndSettle();
      expect(api.sent('GET', _path), hasLength(1));
      await tester.tap(back);
      await tester.pumpAndSettle();

      expect(api.sent('GET', _path), hasLength(2));
      expect(find.text('Nazad'), findsNothing);
    });
  }

  testWidgets('"Sve transakcije" otvara ekran Transakcije', (tester) async {
    final api = _api((_) => json(200, _dashboard()));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    await tester.tap(find.text('Sve transakcije'));
    await tester.pumpAndSettle();

    expect(find.text('PDF izvještaj'), findsOneWidget);
    expect(api.sent('GET', '/admin/transactions'), isNotEmpty);
  });

  testWidgets('"Prijavljene kartice" otvara Kartice s izgubljenim i ukradenim', (tester) async {
    final api = _api((_) => json(200, _dashboard()));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(), size: const Size(1440, 900));

    await tester.tap(find.text('Prijavljene kartice'));
    await tester.pumpAndSettle();

    final list = api.sent('GET', '/admin/cards').where((request) => request.url.queryParameters['pageSize'] == '10');
    expect(list.single.url.queryParameters, containsPair('isReported', 'true'));
    expect(find.text('Prijavljene'), findsOneWidget); // izabran u padajućoj listi statusa
  });

  testWidgets('dashboard na najužem prozoru i u tamnoj temi nema overflowa', (tester) async {
    final api = _api((_) => json(200, _dashboard()));
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());
    await tester.tap(find.byType(ThemeModeButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
