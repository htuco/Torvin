import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/statements/data/statement_providers.dart';
import 'package:torvin_mobile/features/statements/presentation/statement_screen.dart';

import '../support/fake_api.dart';

/// Bilježi šta bi uređaj uradio s PDF-om, umjesto sistemskih dijaloga.
class FakeStatementFiles implements StatementFiles {
  FakeStatementFiles({this.fails = false});

  final bool fails;
  final List<(String action, String fileName, int bytes)> calls = [];

  Future<bool> _record(String action, DownloadedFile file, String fileName) async {
    if (fails) {
      throw StateError('nema štampača');
    }
    calls.add((action, fileName, file.bytes.length));
    return true;
  }

  @override
  Future<bool> save(DownloadedFile file, String fileName) => _record('save', file, fileName);

  @override
  Future<bool> share(DownloadedFile file, String fileName) => _record('share', file, fileName);

  @override
  Future<bool> printPdf(DownloadedFile file, String fileName) => _record('print', file, fileName);
}

void main() {
  final preview = {
    'count': 42,
    'currencyCode': 'BAM',
    'incoming': 1250.0,
    'outgoing': 980.0,
    'net': 270.0,
    'openingBalance': 100.0,
    'closingBalance': 370.0,
  };

  FakeApi api({List<Map<String, dynamic>>? cards, http.Response Function()? previewResponse}) => FakeApi({
    'GET /cards': (_) => json(200, page(cards ?? [cardJson()])),
    'GET /statements/preview': (_) => previewResponse?.call() ?? json(200, preview),
    'GET /statements/pdf': (_) => http.Response.bytes(
      Uint8List.fromList([37, 80, 68, 70]),
      200,
      headers: {'content-type': 'application/pdf', 'content-disposition': 'attachment; filename=izvod_4821.pdf'},
    ),
  });

  Future<FakeStatementFiles> open(WidgetTester tester, FakeApi fake, {bool fails = false}) async {
    final files = FakeStatementFiles(fails: fails);
    await pumpAt(tester, fake, '/statement', overrides: [statementFilesProvider.overrideWithValue(files)]);
    return files;
  }

  Future<void> tapAction(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  test('brzi periodi počinju prvim danom mjeseca, 30 dana unazad i prvim danom kvartala', () {
    final today = DateTime(2026, 5, 20);
    expect(StatementPeriod.thisMonth.from(today), DateTime(2026, 5));
    expect(StatementPeriod.lastThirtyDays.from(today), DateTime(2026, 4, 21));
    expect(StatementPeriod.quarter.from(today), DateTime(2026, 4));
  });

  testWidgets('pregled za tekući mjesec i zadanu karticu', (tester) async {
    final fake = api();
    await open(tester, fake);

    final now = DateTime.now();
    final query = fake.sent('GET', '/statements/preview').single.url.queryParameters;
    expect(query, {
      'cardId': '7',
      'from': DateFormatter.apiDate(DateTime(now.year, now.month)),
      'to': DateFormatter.apiDate(now),
    });
    await tester.scrollUntilVisible(find.text('Krajnje stanje'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('+1.250,00 BAM'), findsOneWidget);
    expect(find.text('−980,00 BAM'), findsOneWidget);
    expect(find.text('+270,00 BAM'), findsOneWidget);
    expect(find.text('370,00 BAM'), findsOneWidget);
  });

  testWidgets('na 360 px iznos s valutom stoji u jednom redu (primjedba 15)', (tester) async {
    // Pravi font, jer je testni (kvadratni znakovi) puno širi od Intera
    final inter = FontLoader(AppTheme.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      final bytes = File('../torvin_core/assets/fonts/Inter-$weight.ttf').readAsBytesSync();
      inter.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await inter.load();
    final large = {...preview, 'incoming': 12345.67, 'closingBalance': 123456.78};
    await open(tester, api(previewResponse: () => json(200, large)));
    tester.view.physicalSize = const Size(360, 844);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Krajnje stanje'), 200, scrollable: find.byType(Scrollable).first);

    for (final amount in ['+12.345,67 BAM', '123.456,78 BAM']) {
      expect(tester.getSize(find.text(amount)).height, 20, reason: amount);
    }
  });

  testWidgets('preuzimanje, dijeljenje i ispis dobijaju PDF s nazivom sa servera', (tester) async {
    final fake = api();
    final files = await open(tester, fake);

    await tapAction(tester, 'Preuzmi PDF');
    expect(find.text('Izvod je sačuvan.'), findsOneWidget);
    // Poruka stoji preko dugmadi pri dnu dok ne istekne
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapAction(tester, 'Podijeli');
    await tapAction(tester, 'Ispiši');

    expect(files.calls, [
      ('save', 'izvod_4821.pdf', 4),
      ('share', 'izvod_4821.pdf', 4),
      ('print', 'izvod_4821.pdf', 4),
    ]);
    expect(fake.sent('GET', '/statements/pdf'), hasLength(3));
  });

  testWidgets('greška uređaja je poruka, a dugmad ostaju upotrebljiva', (tester) async {
    await open(tester, api(), fails: true);

    await tapAction(tester, 'Ispiši');

    expect(find.text('Uređaj nije mogao obraditi PDF. Pokušajte ponovo.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('greška pregleda prikazuje poruku servera i isključuje preuzimanje', (tester) async {
    await open(tester, api(previewResponse: () => json(400, {'message': 'Suzite period.'})));

    await tester.scrollUntilVisible(find.text('Preuzmi PDF'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Suzite period.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('poslije preuzimanja pregled se čita ponovo, da ne pokazuje staro stanje', (tester) async {
    final fake = api();
    await open(tester, fake);
    expect(fake.sent('GET', '/statements/preview'), hasLength(1));

    await tapAction(tester, 'Preuzmi PDF');

    expect(fake.sent('GET', '/statements/preview'), hasLength(2));
  });

  testWidgets('promjena balansa osvježava otvoren izvod', (tester) async {
    final fake = api();
    fake.routes['GET /transactions'] = (_) => json(200, page([]));
    await open(tester, fake);

    refreshCards(tester.element(find.byType(StatementScreen)) as WidgetRef);
    await tester.pumpAndSettle();

    expect(fake.sent('GET', '/statements/preview'), hasLength(2));
  });

  testWidgets('uz veliki font na uskom ekranu pregled ne izlazi preko ivice', (tester) async {
    await open(tester, api());
    tester.view.physicalSize = const Size(320, 844);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Krajnje stanje'), 200, scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });

  testWidgets('neuspjelo povlačenje nadolje prikazuje grešku, bez neuhvaćenog izuzetka', (tester) async {
    final fake = api();
    await open(tester, fake);
    fake.routes['GET /cards'] = (_) => json(500, {'message': 'Server nije dostupan.'});

    await tester.fling(find.text('Generiši izvod transakcija'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Forma se nije učitala'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bez kartice nema forme', (tester) async {
    final fake = api(cards: []);
    await open(tester, fake);

    expect(find.text('Za izvod je potrebna kartica'), findsOneWidget);
    expect(fake.sent('GET', '/statements/preview'), isEmpty);
  });

  testWidgets('dugme u Transakcijama otvara izvod', (tester) async {
    final fake = api();
    fake.routes['GET /transactions'] = (_) => json(200, page([]));
    await pumpAt(tester, fake, '/transactions');

    await tester.tap(find.byTooltip('PDF izvod'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'PDF izvod'), findsOneWidget);
  });
}
