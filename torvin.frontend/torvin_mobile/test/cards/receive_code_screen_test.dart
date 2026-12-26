import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/app/widgets/header_action_button.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/cards/presentation/receive_code_panel.dart';
import 'package:torvin_mobile/features/cards/presentation/receive_code_qr.dart';

import '../support/fake_api.dart';

class _Sharing extends ReceiveCodeSharing {
  final List<Uint8List> shared = [];

  @override
  Future<void> share(Uint8List png) async => shared.add(png);
}

void main() {
  const expiresAt = '2026-11-20T09:30:00Z';
  late DateTime now;
  late bool fail;
  late _Sharing sharing;

  setUp(() {
    now = DateTime(2026, 11, 20, 10, 15);
    fail = false;
    sharing = _Sharing();
  });

  FakeApi api({List<Map<String, dynamic>>? cards, Duration delay = Duration.zero}) {
    final all = cards ?? [cardJson()];
    return FakeApi({
      'GET /cards': (_) => json(200, page(all)),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      for (final card in all) ...{
        'GET /cards/${card['id']}': (_) => json(200, card),
        'GET /cards/${card['id']}/receive-code': (request) {
          if (fail) {
            return json(503, {'message': 'Server trenutno ne odgovara.'});
          }
          final amount = request.url.queryParameters['amount'];
          return json(200, {
            'code': 'torvin:v1:kartica-${card['id']}-${amount ?? 'bez'}',
            'amount': amount == null ? null : double.parse(amount),
            'expiresAt': expiresAt,
          });
        },
      },
    }, delay: delay);
  }

  Future<void> open(WidgetTester tester, FakeApi fake, {bool settle = true}) async {
    final container = await pumpAt(
      tester,
      fake,
      '/cards/7/receive',
      settle: settle,
      overrides: [
        nowProvider.overrideWithValue(() => now),
        receiveCodeSharingProvider.overrideWithValue(sharing),
      ],
    );
    addTearDown(container.dispose);
  }

  /// Odbrojavanje je tajmer, pa se ekran na kraju testa ukloni.
  Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

  Future<void> advance(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  String? shownCode(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.descendant(of: find.byType(ReceiveCodePanel), matching: find.byType(CustomPaint)))
      .map((paint) => paint.painter)
      .whereType<ReceiveCodePainter>()
      .firstOrNull
      ?.data;

  Finder text(String value) => find.text(value, findRichText: true);
  final field = find.byType(AmountField);

  List<String?> amounts(FakeApi fake, {int cardId = 7}) => [
    for (final request in fake.sent('GET', '/cards/$cardId/receive-code')) request.url.queryParameters['amount'],
  ];

  testWidgets('pokazuje karticu, kod i odbrojavanje, a "Novi kod" traži svjež', (tester) async {
    final handle = tester.ensureSemantics();
    final fake = api();
    await open(tester, fake);

    expect(find.text('Glavna ••••\u00A04821'), findsOneWidget);
    expect(find.text('Debitna · uplate stižu u BAM'), findsOneWidget);
    expect(find.text('Promijeni'), findsNothing);
    expect(shownCode(tester), 'torvin:v1:kartica-7-bez');
    expect(text('Važi još 15:00'), findsOneWidget);
    // Čitač ekrana čuje rok, a ne svaku sekundu
    expect(find.bySemanticsLabel('Kod važi do ${DateFormatter.time(DateTime.parse(expiresAt))}'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Važi još')), findsNothing);
    expect(find.bySemanticsLabel('QR kod za primanje novca'), findsOneWidget);

    await advance(tester, const Duration(seconds: 28));
    expect(text('Važi još 14:32'), findsOneWidget);

    await tester.tap(find.text('Novi kod'));
    await tester.pumpAndSettle();
    expect(amounts(fake), [null, null]);
    await advance(tester, Duration.zero);
    expect(text('Važi još 15:00'), findsOneWidget);
    await close(tester);
    handle.dispose();
  });

  testWidgets('čip odmah traži kod s iznosom, a X ga vraća na kod bez iznosa', (tester) async {
    final fake = api();
    await open(tester, fake);

    await tester.ensureVisible(find.text('50 BAM'));
    await tester.tap(find.text('50 BAM'));
    await tester.pumpAndSettle();
    expect(amounts(fake), [null, '50.0']);
    expect(shownCode(tester), 'torvin:v1:kartica-7-50.0');
    expect(text('Traži se 50,00 BAM'), findsOneWidget);
    expect(find.widgetWithText(TextField, '50,00'), findsOneWidget);
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.selection.baseOffset, 5);
    expect(tester.widget<QuickAmountTile>(find.widgetWithText(QuickAmountTile, '50 BAM')).selected, isTrue);

    await tester.tap(find.byTooltip('Obriši iznos'));
    await tester.pumpAndSettle();
    expect(shownCode(tester), 'torvin:v1:kartica-7-bez');
    expect(text('Traži se 50,00 BAM'), findsNothing);
    expect(find.byTooltip('Obriši iznos'), findsNothing);
    await close(tester);
  });

  testWidgets('kucanje sakrije stari kod i traži jedan novi kad stane', (tester) async {
    final fake = api();
    await open(tester, fake);

    await tester.enterText(field, '1');
    await tester.pump(const Duration(milliseconds: 200));
    expect(shownCode(tester), isNull);
    await tester.enterText(field, '12,50');
    await tester.pump(const Duration(milliseconds: 200));
    expect(amounts(fake), [null]);
    expect(shownCode(tester), isNull);

    await tester.pump(AppConstants.receiveCodeTypingDelay);
    await tester.pumpAndSettle();
    expect(amounts(fake), [null, '12.5']);
    expect(shownCode(tester), 'torvin:v1:kartica-7-12.5');
    await close(tester);
  });

  testWidgets('neispravan iznos ima grešku ispod polja i ne pravi kod', (tester) async {
    final fake = api();
    await open(tester, fake);

    await tester.enterText(field, '12.50');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(Validators.amountFormatMessage), findsOneWidget);
    expect(find.text('Kod čeka iznos'), findsOneWidget);
    expect(shownCode(tester), isNull);
    expect(amounts(fake), [null]);
    expect(tester.widget<HeaderActionButton>(find.byType(HeaderActionButton)).onPressed, isNull);

    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(shownCode(tester), 'torvin:v1:kartica-7-bez');
    await close(tester);
  });

  testWidgets('kad kod istekne, novi stigne sam, a zadnji minut je u boji upozorenja', (tester) async {
    final fake = api();
    await open(tester, fake);

    await advance(tester, const Duration(minutes: 14, seconds: 10));
    expect(text('Važi još 00:50'), findsOneWidget);
    final countdown = tester.widget<Text>(find.byWidgetPredicate((w) => w is Text && (w.textSpan?.toPlainText() ?? '').startsWith('Važi')));
    final colors = tester.element(find.byType(ReceiveCodePanel)).torvinColors;
    expect(((countdown.textSpan! as TextSpan).children!.single as TextSpan).style!.color, colors.warningText);

    await advance(tester, const Duration(minutes: 1));
    expect(amounts(fake), [null, null]);
    await advance(tester, Duration.zero);
    expect(text('Važi još 15:00'), findsOneWidget);
    await close(tester);
  });

  testWidgets('istekao kod bez mreže je sakriven, a server se ne zove u krug', (tester) async {
    final fake = api();
    await open(tester, fake);

    fail = true;
    await advance(tester, const Duration(minutes: 16));
    await advance(tester, const Duration(seconds: 5));
    await advance(tester, const Duration(seconds: 5));
    expect(shownCode(tester), isNull);
    expect(find.text('Server trenutno ne odgovara.'), findsOneWidget);
    expect(amounts(fake), [null, null]);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(shownCode(tester), 'torvin:v1:kartica-7-bez');
    await close(tester);
  });

  testWidgets('"Novi kod" bez mreže ostavi kod koji još važi, uz poruku', (tester) async {
    await open(tester, api());

    fail = true;
    await tester.tap(find.text('Novi kod'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(shownCode(tester), 'torvin:v1:kartica-7-bez');
    expect(find.text('Server trenutno ne odgovara.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('kod istekne i kad je "Novi kod" prije toga pao: sakrije se, a server se zove još jednom', (tester) async {
    final fake = api();
    await open(tester, fake);
    fail = true;
    await tester.tap(find.text('Novi kod'));
    await tester.pumpAndSettle();
    expect(shownCode(tester), isNotNull);

    await advance(tester, const Duration(minutes: 16));
    await advance(tester, const Duration(seconds: 5));
    expect(shownCode(tester), isNull);
    expect(amounts(fake), [null, null, null]);
    expect(tester.widget<HeaderActionButton>(find.byType(HeaderActionButton)).onPressed, isNull);
    await close(tester);
  });

  testWidgets('sat telefona vraćen unazad ne produži kod', (tester) async {
    final fake = api();
    await open(tester, fake);

    await advance(tester, const Duration(hours: -1));
    expect(amounts(fake), [null, null]);
    await advance(tester, Duration.zero);
    expect(text('Važi još 15:00'), findsOneWidget);
    await close(tester);
  });

  testWidgets('kartica koja se ne učita ima poruku i ponovni pokušaj', (tester) async {
    var cardFails = true;
    final fake = FakeApi({
      'GET /cards': (_) => json(200, page([])),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'GET /cards/7': (_) => cardFails ? json(503, {'message': 'Kartica nije dostupna.'}) : json(200, cardJson()),
      'GET /cards/7/receive-code': (_) =>
          json(200, {'code': 'torvin:v1:kartica-7', 'amount': null, 'expiresAt': expiresAt}),
    });
    await open(tester, fake);
    expect(find.text('Kartica nije dostupna.'), findsOneWidget);

    cardFails = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(find.text('Glavna ••••\u00A04821'), findsOneWidget);
    await close(tester);
  });

  testWidgets('u pozadini se kod ne obnavlja, a po povratku istekao odmah zamijeni novi', (tester) async {
    final fake = api();
    await open(tester, fake);

    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(const Duration(minutes: 20));
    await tester.pump(const Duration(seconds: 5));
    expect(amounts(fake), [null]);

    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(amounts(fake), [null, null]);
    expect(shownCode(tester), 'torvin:v1:kartica-7-bez');
    await close(tester);
  });

  testWidgets('ekran ispod drugog ekrana ne obnavlja kod', (tester) async {
    final fake = api();
    await open(tester, fake);
    final container = ProviderScope.containerOf(tester.element(find.byType(ReceiveCodePanel)));

    container.read(routerProvider).push('/cards/new');
    await tester.pumpAndSettle();
    await advance(tester, const Duration(minutes: 20));
    expect(amounts(fake), [null]);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(amounts(fake), [null, null]);
    await close(tester);
  });

  testWidgets('"Promijeni" bira drugu aktivnu karticu, a iznos ostaje', (tester) async {
    final fake = api(cards: [cardJson(), cardJson(id: 8, last4: '1290', name: 'Putovanja', currency: 'EUR')]);
    await open(tester, fake);
    await tester.ensureVisible(find.text('20 BAM'));
    await tester.tap(find.text('20 BAM'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Promijeni'));
    await tester.tap(find.text('Promijeni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putovanja •••• 1290'));
    await tester.pumpAndSettle();

    expect(find.text('Debitna · uplate stižu u EUR'), findsOneWidget);
    expect(amounts(fake, cardId: 8), ['20.0']);
    expect(shownCode(tester), 'torvin:v1:kartica-8-20.0');
    expect(text('Traži se 20,00 EUR'), findsOneWidget);
    await close(tester);
  });

  testWidgets('dijeli sliku koda koji je na ekranu', (tester) async {
    await open(tester, api());

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Podijeli kod'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pumpAndSettle();
    expect(sharing.shared, hasLength(1));
    // Potpis PNG formata
    expect(sharing.shared.single.take(4), [0x89, 0x50, 0x4E, 0x47]);
    await close(tester);
  });

  testWidgets('dok se kod pravi, skeleton je na mjestu i u veličini koda', (tester) async {
    await open(tester, api(delay: const Duration(seconds: 1)), settle: false);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final panel = tester.getRect(find.byType(ReceiveCodePanel));
    final block = tester.getRect(
      find.descendant(of: find.byType(SkeletonList), matching: find.byType(SkeletonBlock)).first,
    );

    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(tester.getRect(find.byType(ReceiveCodePanel)), rectMoreOrLessEquals(panel, epsilon: 0.01));
    final code = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ReceiveCodePainter);
    expect(tester.getRect(code), rectMoreOrLessEquals(block, epsilon: 0.01));
    await close(tester);
  });

  testWidgets('360×640 s otvorenom tastaturom: polje ostaje vidljivo i ništa se ne prelije', (tester) async {
    await open(tester, api(cards: [cardJson(), cardJson(id: 8, last4: '1290')]));
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    await tester.showKeyboard(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byType(EditableText)).bottom, lessThanOrEqualTo(640 - 280));
    await close(tester);
  });
}
