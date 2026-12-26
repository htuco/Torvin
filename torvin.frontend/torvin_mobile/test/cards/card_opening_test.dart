import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/filters.dart';
import 'package:torvin_mobile/features/cards/presentation/card_details_screen.dart';
import 'package:torvin_mobile/features/cards/presentation/card_opening.dart';
import 'package:torvin_mobile/features/cards/presentation/card_wallet.dart';
import 'package:torvin_mobile/features/cards/presentation/cards_screen.dart';

import '../support/fake_api.dart';

/// Snop kartica i let kartice na njene detalje.
void main() {
  List<Map<String, dynamic>> wallet(int count) => [
    for (var i = 0; i < count; i++) cardJson(id: 7 + i, last4: '482$i', name: 'Kartica $i', isDefault: i == 0),
  ];

  FakeApi api(List<Map<String, dynamic>> cards, {http.Response Function(http.Request)? details}) => FakeApi({
    'GET /dashboard': (_) => json(200, dashboardJson(balances: [balanceJson('BAM', 1245)], cards: cards)),
    'GET /cards': (_) => json(200, page(cards)),
    'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
    for (final card in cards) ...{
      'GET /cards/${card['id']}': details ?? (_) => json(200, card),
      'GET /cards/${card['id']}/movements': (_) => json(200, page([])),
    },
  });

  // `flutter_test_config` isključuje kretanje, pa ga ovi testovi vraćaju, i to poslije prijave, čiji se ekran stalno
  // pomjera
  Future<void> allowMotion(WidgetTester tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    await tester.pumpAndSettle();
  }

  Finder face(int i) => find.byWidgetPredicate((w) => w is TorvinCard && w.last4Digits == '482$i');
  final details = find.byType(CardDetailsScreen);

  testWidgets('kartica iz snopa odleti na vrh detalja, bez skeletona, a ostale skliznu dolje', (tester) async {
    await pumpAt(tester, api(wallet(3)), '/cards');
    await allowMotion(tester);
    final start = tester.getRect(face(1));
    final front = tester.getTopLeft(face(0)).dy;
    final balances = tester.getTopLeft(find.byType(CardBalances)).dy;

    await tester.tapAt(start.topCenter + const Offset(0, 20));
    await tester.pump();
    await tester.pump();
    expect(details, findsOneWidget);
    expect(find.byType(SkeletonList), findsNothing);
    expect(tester.getRect(face(1).last).top, moreOrLessEquals(start.top, epsilon: 1));

    await tester.pump(const Duration(milliseconds: 150));
    final flying = tester.getRect(face(1).last).top;
    expect(flying, lessThan(start.top));
    expect(tester.getTopLeft(face(0)).dy, greaterThan(front + 100));
    expect(tester.getTopLeft(find.byType(CardBalances)).dy, greaterThan(balances + 100));

    await tester.pumpAndSettle();
    final end = tester.getRect(find.descendant(of: details, matching: face(1)));
    expect(end.top, lessThan(flying));

    // Nazad ide pravo na svoje mjesto, nikad ispod njega
    await tester.binding.handlePopRoute();
    await tester.pump();
    var last = end.top;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final top = tester.getRect(face(1).last).top;
      expect(top, inInclusiveRange(last, start.top + 1));
      last = top;
    }
    await tester.pumpAndSettle();
    expect(details, findsNothing);
    expect(tester.getRect(face(1)), start);
    expect(tester.getTopLeft(face(0)).dy, front);
    expect(tester.getTopLeft(find.byType(CardBalances)).dy, balances);
  });

  testWidgets('detalji pokažu karticu iz liste, pa svjež podatak', (tester) async {
    final cards = wallet(2);
    final fake = FakeApi({
      'GET /cards': (_) => json(200, page(cards)),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'GET /cards/7': (_) => json(200, {...cards.first, 'balance': 990.0}),
      'GET /cards/7/movements': (_) => json(200, page([])),
    }, delay: const Duration(milliseconds: 500));
    await pumpAt(tester, fake, '/cards', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(face(0));
    await tester.pump();
    await tester.pump();
    final amount = find.descendant(of: details, matching: find.textContaining('1.245,00', findRichText: true));
    expect(amount, findsWidgets);
    expect(find.byType(SkeletonList), findsNothing);

    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.descendant(of: details, matching: find.textContaining('990,00', findRichText: true)), findsWidgets);
    expect(amount, findsNothing);
  });

  testWidgets('kartica s Početne odleti na detalje i vrati se', (tester) async {
    await pumpAt(tester, api(wallet(1)), '/dashboard');
    // Vin na Početnoj se stalno pomjera, pa se vrijeme pušta ručno
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final start = tester.getRect(face(0));

    await tester.tap(face(0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(details, findsOneWidget);
    expect(tester.getRect(face(0).last).top, lessThan(start.top));
    expect(tester.getRect(face(0).last).top, greaterThan(100));

    await tester.pump(const Duration(seconds: 1));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(details, findsNothing);
    expect(tester.getRect(face(0)), start);
    // Karusel novosti ima tajmer dok je Početna otvorena
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nova primarna kartica se vrati na prednje mjesto, i kad lista stigne usred leta', (tester) async {
    final cards = wallet(3);
    final fake = FakeApi({
      'GET /cards': (_) => json(200, page(cards)),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'GET /cards/8': (_) => json(200, cards[1]),
      'GET /cards/8/movements': (_) => json(200, page([])),
      'POST /cards/8/default': (_) {
        cards[0]['isDefault'] = false;
        cards[1]['isDefault'] = true;
        return json(200, cards[1]);
      },
    }, delay: const Duration(milliseconds: 100));
    await pumpAt(tester, fake, '/cards', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await allowMotion(tester);
    final front = tester.getRect(face(0));
    final second = tester.getRect(face(1));

    await tester.tapAt(second.topCenter + const Offset(0, 20));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));
    final stack = find.byType(CardWallet);
    expect(find.descendant(of: stack, matching: face(0)), findsOneWidget);
    // Kartica u letu nije i u snopu
    expect(find.descendant(of: stack, matching: face(1)).hitTestable(), findsNothing);

    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(tester.getRect(face(1)), front);
    expect(tester.getRect(face(0)), second);
  });

  testWidgets('red u listi stanja otvara detalje bez leta', (tester) async {
    await pumpAt(tester, api(wallet(2)), '/cards');
    await allowMotion(tester);
    final front = tester.getTopLeft(face(0)).dy;

    await tester.tap(find.textContaining('Kartica 0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(details, findsOneWidget);
    expect(find.descendant(of: details, matching: find.byType(CardHero)), findsNothing);
    expect(tester.getTopLeft(face(0).first).dy, front);
    await tester.pumpAndSettle();
  });

  testWidgets('uz isključeno kretanje detalji se otvore odmah', (tester) async {
    await pumpAt(tester, api(wallet(2)), '/cards');

    await tester.tap(face(0));
    await tester.pumpAndSettle();
    expect(details, findsOneWidget);
    expect(find.byType(CardHero), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CardsScreen), findsOneWidget);
  });

  testWidgets('direktno otvoreni detalji imaju skeleton veličine kartice, a poslije greške ponovni pokušaj', (
    tester,
  ) async {
    var fail = true;
    final fake = FakeApi({
      'GET /cards/7': (_) => fail ? json(503, {'message': 'Server ne radi.'}) : json(200, wallet(1).first),
      'GET /cards/7/movements': (_) => json(200, page([])),
      'GET /cards': (_) => json(200, page(wallet(1))),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
    }, delay: const Duration(seconds: 1));
    await pumpAt(tester, fake, '/cards/7', settle: false);
    final blocks = find.descendant(of: details, matching: find.byType(SkeletonBlock));
    final card = tester.getRect(blocks.first);
    final action = tester.getRect(blocks.at(2));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Server ne radi.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(tester.getRect(find.descendant(of: face(0), matching: find.byType(AspectRatio))), rectMoreOrLessEquals(card, epsilon: 0.01));
    final icon = find.ancestor(of: find.byIcon(LucideIcons.qrCode), matching: find.byType(Container)).first;
    expect(tester.getRect(icon), rectMoreOrLessEquals(action, epsilon: 0.01));
  });

  testWidgets('"Raširi" pokaže cijele kartice, a "Skupi" ih vrati', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAt(tester, api(wallet(5)), '/cards');
    double step() => tester.getTopLeft(face(0)).dy - tester.getTopLeft(face(1)).dy;
    expect(step(), AppConstants.walletStep);
    expect(tester.widget<TorvinCard>(face(1)).digitsOnTop, isTrue);
    expect(tester.widget<TorvinCard>(face(0)).digitsOnTop, isFalse);

    expect(find.bySemanticsLabel('Raširi snop kartica'), findsOneWidget);
    await tester.tap(find.text('Raširi'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(face(0), 200, scrollable: find.byType(Scrollable).last);
    expect(step(), moreOrLessEquals(tester.getSize(face(1)).height + AppConstants.spacingMD, epsilon: 0.01));
    expect(tester.widget<TorvinCard>(face(1)).digitsOnTop, isFalse);

    await tester.scrollUntilVisible(find.text('Skupi'), -200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Skupi'));
    await tester.pumpAndSettle();
    expect(step(), AppConstants.walletStep);
    handle.dispose();
  });

  testWidgets('snop se raširi pri otvaranju, a povlačenje ga rastegne i pusti', (tester) async {
    await pumpAt(tester, api(wallet(2)), '/transactions');
    await allowMotion(tester);
    double step() => tester.getTopLeft(face(0)).dy - tester.getTopLeft(face(1)).dy;
    await tester.tap(find.text('Kartice'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 20));
    expect(step(), inExclusiveRange(AppConstants.walletClosedStep, AppConstants.walletStep));
    await tester.pumpAndSettle();
    expect(step(), AppConstants.walletStep);

    final finger = await tester.startGesture(tester.getCenter(face(0)));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 200));
    await tester.pump();
    expect(step(), greaterThan(AppConstants.walletStep + 10));

    await finger.up();
    await tester.pumpAndSettle();
    expect(step(), AppConstants.walletStep);
    expect(details, findsNothing);
  });

  testWidgets('jedna kartica nema "Raširi"', (tester) async {
    await pumpAt(tester, api(wallet(1)), '/cards');
    expect(find.text('Raširi'), findsNothing);
  });

  testWidgets('uz filter dugme ostaje iznad snopa', (tester) async {
    await pumpAt(tester, api(wallet(2)), '/cards');
    await tester.tap(find.text('Blokirane'));
    await tester.pumpAndSettle();

    expect(find.byType(TorvinFilterSummary), findsOneWidget);
    // Broj kartica je u sažetku filtera, pa uz dugme ostaje samo zbir
    expect(find.text('Ukupno 2.490,00\u00A0BAM', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Raširi'));
    await tester.pumpAndSettle();
    expect(find.text('Skupi'), findsOneWidget);
  });
}
