import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/document_printer.dart';
import 'package:torvin_desktop/shared/file_saver.dart';

import '../support/fake_api.dart';

const _transactions = '/admin/reports/transactions';
const _cards = '/admin/reports/cards';

class _FakeSaver extends FileSaver {
  _FakeSaver({this.error});

  final Exception? error;
  final List<DownloadedFile> files = [];

  @override
  Future<String?> savePdf(DownloadedFile file, {required String fallbackName}) async {
    files.add(file);
    if (error case final error?) {
      throw error;
    }
    return file.fileName ?? fallbackName;
  }
}

class _FakePrinter extends DocumentPrinter {
  _FakePrinter({this.printed = true, this.fails = false});

  final bool printed;
  final bool fails;
  final List<bool> landscape = [];

  /// Ispis traje dok se ne završi.
  Completer<void>? gate;
  final List<DownloadedFile> files = [];

  @override
  Future<bool> printPdf(DownloadedFile file, {required String fallbackName, required bool landscape}) async {
    files.add(file);
    this.landscape.add(landscape);
    await gate?.future;
    if (fails) {
      throw const DocumentPrintException();
    }
    return printed;
  }
}

http.Response _reference(List<(int, String)> items) => page([
  for (final (id, name) in items) {'id': id, 'code': name, 'name': name, 'description': null},
], pageSize: 100);

FakeApi _api({int count = 25, bool Function()? failPreview, bool Function()? failPdf}) {
  http.Response preview(Map<String, Object> group) => failPreview?.call() ?? false
      ? json(503, {'message': 'Servis nije dostupan.'})
      : json(200, {
          'count': count,
          'maxRows': 10000,
          'groups': [if (count > 0) group],
          'totals': [
            if (count > 0) {'currencyCode': 'BAM', 'total': 96412.7},
          ],
        });
  http.Response pdf(String name) => failPdf?.call() ?? false
      ? json(400, {'message': 'Suzite filtere.'})
      : http.Response.bytes([37, 80, 68, 70], 200, headers: {'content-disposition': 'attachment; filename=$name'});

  return FakeApi({
    'GET $_transactions/preview': (_) => preview({
      'transactionTypeName': 'Interni transfer',
      'transactionStatusName': 'Izvršena',
      'currencyCode': 'BAM',
      'count': count,
      'amount': 96412.7,
    }),
    'GET $_transactions/pdf': (_) => pdf('transakcije.pdf'),
    'GET $_cards/preview': (_) => preview({
      'cardStatusName': 'Aktivna',
      'cardTypeName': 'Standardna',
      'currencyCode': 'BAM',
      'count': count,
      'balance': 96412.7,
    }),
    'GET $_cards/pdf': (_) => pdf('stanje-kartica.pdf'),
    'GET /transaction-statuses': (_) => _reference([(1, 'Izvršena'), (2, 'Neuspjela')]),
    'GET /transaction-types': (_) => _reference([(1, 'Interni transfer')]),
    'GET /card-statuses': (_) => _reference([(5, 'Aktivna'), (6, 'Blokirana')]),
    'GET /card-types': (_) => _reference([(7, 'Standardna')]),
  });
}

Future<void> _open(
  WidgetTester tester,
  FakeApi api, {
  FileSaver? saver,
  DocumentPrinter? printer,
  Size size = const Size(1280, 800),
}) => pumpAdminAt(
  tester,
  api,
  '/reports',
  session: adminSession(),
  size: size,
  overrides: [
    if (saver != null) fileSaverProvider.overrideWithValue(saver),
    if (printer != null) documentPrinterProvider.overrideWithValue(printer),
  ],
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, int dropdown, String option) async {
  await _tap(tester, find.byType(DropdownButton<int?>).at(dropdown));
  await _tap(tester, find.text(option).last);
}

bool _enabled(WidgetTester tester, String label) => tester
    .widget<ButtonStyleButton>(
      find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton)),
    )
    .enabled;

void main() {
  testWidgets('transakcije: isti filter ide u pregled i u PDF', (tester) async {
    final api = _api();
    final saver = _FakeSaver();
    await _open(tester, api, saver: saver);
    expect(find.text('Interni transfer · Izvršena (25)'), findsOneWidget);
    expect(find.text('Ukupno (25)'), findsOneWidget);

    await _choose(tester, 0, 'Neuspjela');
    await _choose(tester, 1, 'Interni transfer');
    await _tap(tester, find.text('Preuzmi PDF'));

    const query = {'transactionStatusId': '2', 'transactionTypeId': '1'};
    expect(api.sent('GET', '$_transactions/preview').last.url.queryParameters, query);
    expect(api.sent('GET', '$_transactions/pdf').single.url.queryParameters, query);
    expect(saver.files.single.bytes, [37, 80, 68, 70]);
    expect(find.text('Izvještaj transakcije.pdf je sačuvan.'), findsOneWidget);
  });

  testWidgets('kartice imaju svoje šifarnike, bez perioda, i počinju bez filtera', (tester) async {
    final api = _api();
    final printer = _FakePrinter();
    await _open(tester, api, printer: printer);
    await _choose(tester, 0, 'Neuspjela');
    await _tap(tester, find.text('Stanje kartica'));

    expect(api.sent('GET', '$_cards/preview').single.url.queryParameters, isEmpty);
    expect(find.text('Aktivna · Standardna (25)'), findsOneWidget);
    expect(find.text('Stanje na današnji dan.'), findsOneWidget);
    expect(find.text('Svi datumi'), findsNothing);

    await _choose(tester, 0, 'Blokirana');
    await _tap(tester, find.text('Ispiši'));
    expect(api.sent('GET', '$_cards/pdf').single.url.queryParameters, {'cardStatusId': '6'});
    expect(printer.files.single.fileName, 'stanje-kartica.pdf');

    // Izvještaj transakcija je položen, a kartica uspravan, kao PDF sa servera
    await _tap(tester, find.text('Transakcije').last);
    await _tap(tester, find.text('Ispiši'));
    expect(printer.landscape, [false, true]);
  });

  testWidgets('uspješan ispis ima poruku, a otkazan nema', (tester) async {
    await _open(tester, _api(), printer: _FakePrinter(printed: false));
    await _tap(tester, find.text('Ispiši'));
    expect(find.byType(SnackBar), findsNothing);
    expect(find.textContaining('Ispis nije uspio', findRichText: true), findsNothing);
    expect(_enabled(tester, 'Ispiši'), isTrue);
  });

  testWidgets('dok ispis traje, izvještaj i filteri su zaključani', (tester) async {
    final api = _api();
    final printer = _FakePrinter()..gate = Completer<void>();
    await _open(tester, api, printer: printer);
    await tester.tap(find.text('Ispiši'));
    await tester.pump();
    await tester.pump();
    expect(_enabled(tester, 'Preuzmi PDF'), isFalse);

    await tester.tap(find.text('Stanje kartica'));
    await tester.tap(find.byType(DropdownButton<int?>).first, warnIfMissed: false);
    await tester.pump();
    expect(api.sent('GET', '$_cards/preview'), isEmpty);
    expect(find.text('Neuspjela'), findsNothing);

    printer.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Izvještaj je poslan na štampač.'), findsOneWidget);
    await _tap(tester, find.text('Stanje kartica'));
    expect(api.sent('GET', '$_cards/preview'), hasLength(1));
  });

  testWidgets('greška štampača stoji iznad pregleda i nestaje s novim parametrima', (tester) async {
    await _open(tester, _api(), printer: _FakePrinter(fails: true));
    await _tap(tester, find.text('Ispiši'));
    final error = find.textContaining('Ispis nije uspio. Provjerite štampač', findRichText: true);
    expect(error, findsOneWidget);

    await _choose(tester, 0, 'Neuspjela');
    expect(error, findsNothing);
  });

  testWidgets('greška servera i greška upisa imaju svoju poruku', (tester) async {
    var fail = true;
    await _open(
      tester,
      _api(failPdf: () => fail),
      saver: _FakeSaver(error: const FileSystemException('zaključan')),
    );
    await _tap(tester, find.text('Preuzmi PDF'));
    expect(find.textContaining('Izvještaj nije preuzet. Suzite filtere.', findRichText: true), findsOneWidget);

    fail = false;
    await _tap(tester, find.text('Preuzmi PDF'));
    expect(find.textContaining('Izvještaj nije sačuvan.', findRichText: true), findsOneWidget);
  });

  testWidgets('bez podataka su dugmad onemogućena uz razlog, a filteri se mogu ukloniti', (tester) async {
    await _open(tester, _api(count: 0));
    expect(_enabled(tester, 'Preuzmi PDF'), isFalse);
    expect(_enabled(tester, 'Ispiši'), isFalse);
    expect(find.byTooltip('Nema transakcija za izvještaj.'), findsNWidgets(2));
    expect(find.text('Ukloni filtere'), findsNothing);

    await _choose(tester, 0, 'Neuspjela');
    await _tap(tester, find.text('Ukloni filtere'));
    expect(find.text('Svi statusi'), findsOneWidget);
  });

  testWidgets('previše stavki onemogućava dugmad uz razlog', (tester) async {
    await _open(tester, _api(count: 12000));
    expect(_enabled(tester, 'Preuzmi PDF'), isFalse);
    expect(find.byTooltip('Izvještaj ima 12.000 stavki, a najviše je 10.000. Suzite filtere.'), findsNWidgets(2));
  });

  testWidgets('greška pregleda ima ponovni pokušaj', (tester) async {
    var fail = true;
    await _open(tester, _api(failPreview: () => fail));
    expect(find.text('Servis nije dostupan.'), findsOneWidget);
    expect(_enabled(tester, 'Preuzmi PDF'), isFalse);

    fail = false;
    await _tap(tester, find.text('Pokušaj ponovo'));
    expect(find.text('Ukupno (25)'), findsOneWidget);
    expect(_enabled(tester, 'Preuzmi PDF'), isTrue);
  });

  testWidgets('na 1280×720 i u tamnoj temi nema overflowa', (tester) async {
    await _open(tester, _api(), size: const Size(1280, 720));
    await _tap(tester, find.byType(ThemeModeButton));
    await _tap(tester, find.text('Stanje kartica'));
    expect(tester.takeException(), isNull);
  });
}
