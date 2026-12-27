import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/transactions/presentation/transactions_screen.dart';

import '../support/fake_api.dart';

void main() {
  const createdAt = '2026-11-20T09:15:00Z';

  /// Historija vraća jednu transakciju, a uz filter smjera "Primljeno" nijednu.
  FakeApi api() => FakeApi({
        'GET /transactions': (request) => json(200, page([
              if (request.url.queryParameters['direction'] != 'Received') transactionJson(note: 'Večera'),
            ])),
        'GET /transactions/1': (_) => json(200, transactionJson(note: 'Večera')),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'GET /favorite-recipients': (_) => json(200, page([])),
      });

  Map<String, String> lastQuery(FakeApi fake) => fake.sent('GET', '/transactions').last.url.queryParameters;

  Finder field(String label) => find.widgetWithText(TorvinTextField, label);

  testWidgets('grupiše po danu, a smjer i pretraga idu u upit', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions');

    expect(find.text(DateFormatter.dayHeader(DateTime.parse(createdAt)).toUpperCase()), findsOneWidget);
    expect(find.text('Marko Petrović'), findsOneWidget);
    // U redu i kao zbir dana u zaglavlju
    expect(find.text('−120,00 BAM'), findsNWidgets(2));

    await tester.tap(find.text('Poslano'));
    await tester.pumpAndSettle();
    expect(lastQuery(fake)['direction'], 'Sent');

    await tester.enterText(find.byType(TextField), 'večera');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(lastQuery(fake)['fts'], 'večera');
    expect(lastQuery(fake)['direction'], 'Sent');
  });

  testWidgets('zbir dana broji i poništenu transakciju, pa se s korekcijom poništava', (tester) async {
    final original = transactionJson()
      ..['transactionStatusCode'] = 'Reversed'
      ..['transactionStatusName'] = 'Poništena';
    final correction = transactionJson(direction: 'Received')..['id'] = 2;
    final fake = api()..routes['GET /transactions'] = (_) => json(200, page([correction, original]));
    await pumpAt(tester, fake, '/transactions');

    expect(find.text('0,00 BAM'), findsOneWidget);
  });

  testWidgets('zbir dana broji dopunu kao priliv', (tester) async {
    final topUp = transactionJson(direction: 'Received', amount: 200, typeCode: 'TopUp', typeName: 'Dopuna')..['id'] = 2;
    final fake = api()..routes['GET /transactions'] = (_) => json(200, page([topUp, transactionJson()]));
    await pumpAt(tester, fake, '/transactions');

    expect(find.text('+80,00 BAM'), findsOneWidget);
  });

  testWidgets('prazno uz filter nudi "Ukloni filtere", koje vraća historiju bez filtera', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions');

    await tester.tap(find.text('Primljeno'));
    await tester.pumpAndSettle();
    expect(find.text('Nema rezultata'), findsOneWidget);

    await tester.tap(find.text('Ukloni filtere'));
    await tester.pumpAndSettle();
    expect(lastQuery(fake).containsKey('direction'), isFalse);
    expect(find.text('Marko Petrović'), findsOneWidget);
  });

  testWidgets('filter iznosa: "do" manje od "od" ne prolazi, a ispravan raspon ide u upit', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions');

    await tester.tap(find.text('Iznos'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Iznos od'), '200');
    await tester.enterText(field('Iznos do'), '50');
    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();
    expect(find.text('Iznos do ne može biti manji od iznosa od.'), findsOneWidget);

    await tester.enterText(field('Iznos do'), '300');
    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();
    expect(lastQuery(fake)['amountFrom'], '200.0');
    expect(lastQuery(fake)['amountTo'], '300.0');
    expect(find.text('200,00 – 300,00'), findsOneWidget);
    expect(find.text('1 transakcija'), findsOneWidget);

    // X u uključenom čipu briše filter bez otvaranja sheeta. Čip je zadnji u redu, pa se prvo doskrola
    await tester.ensureVisible(find.byTooltip('Ukloni filter Iznos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ukloni filter Iznos'));
    await tester.pumpAndSettle();
    expect(lastQuery(fake).containsKey('amountFrom'), isFalse);
  });

  testWidgets('period se bira brzim izborom u sheetu, a čip pokazuje mjesec', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions');

    await tester.tap(find.text('Period'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prošli mjesec'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    expect(lastQuery(fake)['dateFrom'], DateFormatter.dayStartUtc(previous));
    expect(lastQuery(fake)['dateTo'], DateFormatter.dayStartUtc(DateTime(now.year, now.month)));
    expect(find.text(DateFormatter.monthYear(previous.year, previous.month)), findsOneWidget);
  });

  testWidgets('dodir na red otvara detalje transakcije', (tester) async {
    await pumpAt(tester, api(), '/transactions');

    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Detalji transakcije'), findsOneWidget);
    expect(find.text('Večera'), findsOneWidget);
  });

  testWidgets('tab nema AppBar: naslov 30/38 i "+" 44 koje otvara formu slanja (1o)', (tester) async {
    await pumpAt(tester, api(), '/transactions');

    expect(find.descendant(of: find.byType(TransactionsScreen), matching: find.byType(AppBar)), findsNothing);
    final title = find.descendant(of: find.byType(TransactionsScreen), matching: find.text('Transakcije'));
    expect(tester.widget<Text>(title).style!.fontSize, 30);
    final send = find.byTooltip('Pošalji novac');
    expect(tester.getSize(send), const Size.square(AppConstants.headerButtonSize));

    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nova transakcija'), findsOneWidget);
  });

  testWidgets('zaglavlje dana je 12/16, 600, sekundarno, velikim slovima (v3 §1)', (tester) async {
    await pumpAt(tester, api(), '/transactions');

    final day = tester.widget<Text>(find.text(DateFormatter.dayHeader(DateTime.parse(createdAt)).toUpperCase())).style!;
    expect((day.fontSize, day.fontSize! * day.height!, day.fontWeight), (12, 16, FontWeight.w600));
    expect(day.color, AppTheme.lightTheme.colorScheme.onSurfaceVariant);
  });

  testWidgets('bez transakcija: tekst iz DS-a, ikona inbox i "Pošalji novac"', (tester) async {
    final fake = FakeApi({
      'GET /transactions': (_) => json(200, page([])),
      'GET /cards': (_) => json(200, page([cardJson()])),
    });
    await pumpAt(tester, fake, '/transactions');

    expect(find.text('Kada pošaljete ili primite novac, pojaviće se ovdje.'), findsOneWidget);
    expect(find.byIcon(LucideIcons.inbox), findsOneWidget);
  });

  testWidgets('čip perioda ima kalendar i strelicu, a aktivan filter X koji ga uklanja (1o, 1r)', (tester) async {
    await pumpAt(tester, api(), '/transactions');

    final period = find.ancestor(of: find.text('Period'), matching: find.byType(InkWell)).first;
    expect(find.descendant(of: period, matching: find.byIcon(LucideIcons.calendar)), findsOneWidget);
    expect(find.descendant(of: period, matching: find.byIcon(LucideIcons.chevronDown)), findsOneWidget);
    expect(tester.getSize(period).height, AppConstants.filterChipHeight);
    expect(find.byTooltip('Ukloni filter'), findsNothing);
  });

  testWidgets('"+" pod mišem i pritisnut je tamnija puna boja, bez providnog sloja (DS)', (tester) async {
    await pumpAt(tester, api(), '/transactions');

    final style = tester
        .widget<IconButton>(find.ancestor(of: find.byIcon(LucideIcons.plus), matching: find.byType(IconButton)))
        .style!;
    final scheme = AppTheme.lightTheme.colorScheme;
    expect(style.overlayColor!.resolve({WidgetState.pressed}), Colors.transparent);
    expect(style.backgroundColor!.resolve({WidgetState.pressed}), AppTheme.primaryPressed(scheme));
    expect(style.backgroundColor!.resolve({}), scheme.primary);
  });
}
