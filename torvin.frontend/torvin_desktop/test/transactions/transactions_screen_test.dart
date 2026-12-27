import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/transactions/presentation/transactions_screen.dart';
import 'package:torvin_desktop/shared/file_saver.dart';

import '../support/fake_api.dart';

const String _path = '/admin/transactions';
const String _preview = '/admin/reports/transactions/preview';
const String _pdf = '/admin/reports/transactions/pdf';
const String _anomalies = '/admin/anomalies';

/// ID iz odgovora servera koji se ne smije naći na ekranu (upute §6).
const int _id = 7731;

Map<String, dynamic> _transaction({double? anomalyScore}) => {
  'id': _id,
  'referenceNumber': 'TRV-260505-912144',
  'amount': 500.0,
  'currencyCode': 'BAM',
  'transactionTypeCode': 'Transfer',
  'transactionTypeName': 'Interni transfer',
  'transactionStatusCode': 'Completed',
  'transactionStatusName': 'Izvršena',
  'transactionCategoryName': null,
  'note': 'Za kiriju',
  'senderUserId': 8841,
  'senderFirstName': 'Ana',
  'senderLastName': 'Kapić',
  'senderCardId': 8842,
  'senderCardLast4': '4821',
  'receiverUserId': 8843,
  'receiverFirstName': 'Amra',
  'receiverLastName': 'Hodžić',
  'receiverCardId': null,
  'receiverCardLast4': null,
  'anomalyScore': anomalyScore,
  'createdAt': '2026-05-05T10:00:00Z',
};

class _FakeSaver extends FileSaver {
  _FakeSaver({this.result = 'transakcije.pdf', this.error});

  final String? result;
  final Exception? error;
  final List<DownloadedFile> files = [];

  @override
  Future<String?> savePdf(DownloadedFile file, {required String fallbackName}) async {
    files.add(file);
    if (error case final error?) {
      throw error;
    }
    return result;
  }
}

class _Server {
  _Server({this.anomalyScore});

  final double? anomalyScore;
  int total = 25;
  int count = 25;
  bool failList = false;
  bool failDetail = false;
  http.Response Function()? pdf;

  late final FakeApi api = FakeApi({
    'GET $_path': (request) {
      final query = request.url.queryParameters;
      if (query['pageSize'] == '1') {
        return json(200, {'items': [], 'totalCount': 184390, 'page': 1, 'pageSize': 1});
      }
      if (failList) {
        return json(503, {'message': 'Servis nije dostupan.'});
      }
      return json(200, {
        'items': [if (total > 0) _transaction(anomalyScore: anomalyScore)],
        'totalCount': total,
        'page': int.parse(query['page']!),
        'pageSize': 10,
      });
    },
    'GET $_path/$_id': (_) => failDetail
        ? json(503, {'message': 'Servis nije dostupan.'})
        : json(200, _transaction(anomalyScore: anomalyScore)),
    'GET $_preview': (_) => json(200, {
      'count': count,
      'maxRows': 10000,
      'groups': [
        {
          'transactionTypeName': 'Interni transfer',
          'transactionStatusName': 'Izvršena',
          'currencyCode': 'BAM',
          'count': count,
          'amount': 96412.7,
        },
      ],
      'totals': [
        {'currencyCode': 'BAM', 'total': 96412.7},
        {'currencyCode': 'EUR', 'total': 80.0},
      ],
    }),
    'GET $_pdf': (_) =>
        pdf?.call() ??
        http.Response.bytes([37, 80, 68, 70], 200, headers: {'content-disposition': 'attachment; filename=t.pdf'}),
    'GET $_anomalies': (_) => json(200, {
      'items': [
        for (final id in [1, _id])
          {
            'id': 1,
            'transactionId': id,
            'referenceNumber': 'TRV-2026-000$id',
            'senderUserId': 5,
            'senderFirstName': 'Amra',
            'senderLastName': 'Hodžić',
            'receiverFirstName': 'Emir',
            'receiverLastName': 'Sarić',
            'amount': 120,
            'currencyCode': 'BAM',
            'transactionCreatedAt': '2026-05-04T10:00:00Z',
            'isAnomaly': true,
            'score': id == _id ? 0.81 : 0.2,
            'amountScore': 0.4,
            'frequencyScore': 0.11,
            'timeScore': 0.1,
            'recipientScore': 0.2,
          },
      ],
      'totalCount': 2,
      'page': 1,
      'pageSize': 10,
    }),
    'GET /transaction-statuses': (_) => _reference([(1, 'Izvršena'), (2, 'Neuspjela')]),
    'GET /transaction-types': (_) => _reference([(1, 'Interni transfer'), (4, 'Trajni nalog')]),
    'GET /admin/reversal-requests': (_) => pendingCount(0),
  });

  static http.Response _reference(List<(int, String)> items) => json(200, {
    'items': [
      for (final (id, name) in items) {'id': id, 'code': name, 'name': name},
    ],
    'totalCount': items.length,
    'page': 1,
    'pageSize': 100,
  });

  List<Map<String, String>> get lists => [
    for (final request in api.sent('GET', _path))
      if (request.url.queryParameters['pageSize'] == '10') request.url.queryParameters,
  ];
}

Future<void> _open(WidgetTester tester, _Server server, {Size size = const Size(1440, 900), FileSaver? saver}) =>
    pumpAdminAt(
      tester,
      server.api,
      '/transactions',
      session: adminSession(),
      size: size,
      overrides: [if (saver != null) fileSaverProvider.overrideWithValue(saver)],
    );

/// Redom: pretraga, iznos od, iznos do.
Finder _field(int index) => find.byType(TextField).at(index);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test('oblik riječi "transakcija" po broju', () {
    expect([1, 2, 5, 12, 22, 112, 1248].map(TransactionsScreen.countWord), [
      'transakcija',
      'transakcije',
      'transakcija',
      'transakcija',
      'transakcije',
      'transakcija',
      'transakcija',
    ]);
  });

  for (final size in const [Size(1280, 800), Size(1440, 900)]) {
    testWidgets('lista, zbir i detalji stanu na ${size.width.toInt()}, bez ID-eva', (tester) async {
      final server = _Server(anomalyScore: 0.81);
      await _open(tester, server, size: size);

      expect(find.text('184.390 ukupno'), findsOneWidget);
      expect(find.text('25 transakcija za filter · zbir 96.412,70 BAM · 80,00 EUR'), findsOneWidget);
      expect(find.text('Primalac'), findsOneWidget);
      expect(find.byTooltip('Označena kao anomalija, skor 81 %'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _tap(tester, find.text('TRV-260505-912144'));
      expect(find.text('Ana Kapić · •••• 4821'), findsOneWidget);
      expect(find.text('Za kiriju'), findsOneWidget);
      expect(find.text('Bez kategorije'), findsOneWidget);
      expect(find.text('81 %'), findsOneWidget);
      expect(find.text('11 %'), findsOneWidget);
      expect(server.api.sent('GET', _anomalies).single.url.queryParameters['fts'], 'TRV-260505-912144');
      expect(find.textContaining('$_id'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('transakcija bez skora ne traži signale', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('TRV-260505-912144'));

    expect(find.text('Anomalija'), findsNothing);
    expect(server.api.sent('GET', _anomalies), isEmpty);
  });

  testWidgets('filteri idu na server tek na "Primijeni", isti za listu i zbir', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await tester.enterText(_field(0), 'Ana Kapić');
    await tester.enterText(_field(1), '50,00');
    await tester.enterText(_field(2), '1.200,00');
    await _tap(tester, find.text('Svi'));
    await _tap(tester, find.text('Neuspjela').last);
    await _tap(tester, find.text('Svi tipovi'));
    await _tap(tester, find.text('Trajni nalog').last);
    await tester.pump(const Duration(seconds: 1));
    expect(server.lists, hasLength(1));

    await _tap(tester, find.text('Primijeni'));
    const filters = {
      'fts': 'Ana Kapić',
      'amountFrom': '50.0',
      'amountTo': '1200.0',
      'transactionStatusId': '2',
      'transactionTypeId': '4',
    };
    expect(server.lists.last, {'page': '1', 'pageSize': '10', ...filters});
    expect(server.api.sent('GET', _preview).last.url.queryParameters, filters);

    await _tap(tester, find.byTooltip('Poništi filtere'));
    expect(server.lists.last, {'page': '1', 'pageSize': '10'});
    expect(find.text('Ana Kapić'), findsOneWidget); // samo pošiljalac u redu, polje pretrage je prazno
  });

  testWidgets('iznos do manji od iznosa od daje grešku bez poziva', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await tester.enterText(_field(1), '100');
    await tester.enterText(_field(2), '50');
    await _tap(tester, find.text('Primijeni'));

    expect(find.text(Validators.amountRangeMessage), findsOneWidget);
    expect(server.lists, hasLength(1));

    await tester.enterText(_field(2), '200');
    await tester.pump();
    expect(find.text(Validators.amountRangeMessage), findsNothing);
  });

  testWidgets('panel čiji se detalji ne učitaju može se zatvoriti', (tester) async {
    final server = _Server()..failDetail = true;
    await _open(tester, server);
    await _tap(tester, find.text('TRV-260505-912144'));
    expect(find.text('Detalji nisu učitani'), findsOneWidget);

    await _tap(tester, find.byTooltip('Zatvori detalje'));
    expect(find.text('Detalji nisu učitani'), findsNothing);
    expect(find.text('Primalac'), findsOneWidget);
  });

  testWidgets('nova stranica ne računa zbir ponovo', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('2'));

    expect(server.lists.last['page'], '2');
    expect(server.api.sent('GET', _preview), hasLength(1));
  });

  testWidgets('prazan filter pokazuje čipove, a X uklanja samo svoj (2h)', (tester) async {
    final server = _Server();
    await _open(tester, server);
    server.total = 0;
    server.count = 0;
    await tester.enterText(_field(0), 'nedim');
    await tester.enterText(_field(1), '5000');
    await _tap(tester, find.text('Primijeni'));

    expect(find.text('Nema transakcija za ove filtere'), findsOneWidget);
    expect(find.text('Primijeni'), findsNothing);
    await _tap(tester, find.text('Iznos ≥ 5.000,00'));
    expect(server.lists.last, {'page': '1', 'pageSize': '10', 'fts': 'nedim'});

    server.total = 25;
    await _tap(tester, find.text('Ukloni sve filtere'));
    expect(server.lists.last, {'page': '1', 'pageSize': '10'});
    expect(find.text('Primijeni'), findsOneWidget);
  });

  testWidgets('greška stranice nudi ponovni pokušaj i povratak na prvu (2i)', (tester) async {
    final server = _Server();
    await _open(tester, server);
    server.failList = true;
    await _tap(tester, find.text('3'));

    expect(find.text('Stranica 3 nije učitana'), findsOneWidget);
    expect(find.text('Servis nije dostupan.'), findsOneWidget);
    server.failList = false;
    await _tap(tester, find.text('Nazad na stranicu 1'));
    expect(server.lists.last['page'], '1');
    expect(find.text('TRV-260505-912144'), findsOneWidget);
  });

  test('naziv bez ekstenzije ne prepisuje postojeći PDF', () async {
    final folder = await Directory.systemTemp.createTemp('torvin_pdf');
    addTearDown(() => folder.delete(recursive: true));
    final chosen = '${folder.path}${Platform.pathSeparator}april';

    expect(await FileSaver.write(chosen, [1]), 'april.pdf');
    await expectLater(FileSaver.write(chosen, [2]), throwsA(isA<PathExistsException>()));
    expect(await File('$chosen.pdf').readAsBytes(), [1]);
    // S ekstenzijom je sistemski dijalog već pitao za prepisivanje
    await FileSaver.write('$chosen.pdf', [3]);
    expect(await File('$chosen.pdf').readAsBytes(), [3]);
  });

  group('PDF izvještaj', () {
    testWidgets('postojeći fajl daje poruku da se izabere drugi naziv', (tester) async {
      await _open(tester, _Server(), saver: _FakeSaver(error: const PathExistsException('april.pdf', OSError())));
      await _tap(tester, find.text('PDF izvještaj'));
      await _tap(tester, find.text('Preuzmi PDF'));

      expect(find.textContaining('Izaberite drugi naziv.', findRichText: true), findsOneWidget);
    });

    testWidgets('šalje primijenjeni filter, a ne nacrt, i javi naziv fajla', (tester) async {
      final server = _Server();
      final saver = _FakeSaver();
      await _open(tester, server, saver: saver);
      await tester.enterText(_field(0), 'Ana');
      await _tap(tester, find.text('Primijeni'));
      await tester.enterText(_field(0), 'nacrt');

      await _tap(tester, find.text('PDF izvještaj'));
      expect(find.text('Interni transfer · Izvršena (25)'), findsOneWidget);
      expect(find.text('Ukupno (25)'), findsOneWidget);
      await _tap(tester, find.text('Preuzmi PDF'));

      expect(server.api.sent('GET', _pdf).single.url.queryParameters, {'fts': 'Ana'});
      expect(saver.files.single.bytes, [37, 80, 68, 70]);
      expect(saver.files.single.fileName, 't.pdf');
      expect(find.text('Izvještaj transakcije.pdf je sačuvan.'), findsOneWidget);
      expect(find.byType(TorvinDialog), findsNothing);
    });

    testWidgets('odustajanje od mjesta je bez poruke, a dijalog ostaje', (tester) async {
      await _open(tester, _Server(), saver: _FakeSaver(result: null));
      await _tap(tester, find.text('PDF izvještaj'));
      await _tap(tester, find.text('Preuzmi PDF'));

      expect(find.byType(TorvinDialog), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('nije sačuvan'), findsNothing);
    });

    testWidgets('greška servera i greška upisa su u dijalogu', (tester) async {
      final server = _Server()..pdf = () => json(400, {'message': 'Suzite filtere.'});
      await _open(tester, server, saver: _FakeSaver(error: const FileSystemException('zaključan')));
      await _tap(tester, find.text('PDF izvještaj'));
      await _tap(tester, find.text('Preuzmi PDF'));
      expect(find.textContaining('Suzite filtere.', findRichText: true), findsOneWidget);

      server.pdf = null;
      await _tap(tester, find.text('Pokušaj ponovo'));
      expect(find.textContaining('Izvještaj nije sačuvan.', findRichText: true), findsOneWidget);
    });

    testWidgets('više od najvećeg broja redova onemogućava dugme uz razlog', (tester) async {
      await _open(tester, _Server()..count = 12000);

      expect(find.byTooltip('Izvještaj ima 12.000 stavki, a najviše je 10.000. Suzite filtere.'), findsOneWidget);
      await _tap(tester, find.text('PDF izvještaj'));
      expect(find.byType(TorvinDialog), findsNothing);
    });
  });
}
