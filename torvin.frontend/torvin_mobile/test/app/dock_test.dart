import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/shell/torvin_dock.dart';
import 'package:torvin_mobile/features/transactions/presentation/transaction_tile.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api({int unread = 0, int transactions = 1}) => FakeApi({
        'GET /dashboard': (_) => json(200, dashboardJson(
              balances: [balanceJson('BAM', 1245)],
              cards: [cardJson()],
              transactions: [transactionJson()],
            )),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /transactions': (_) =>
            json(200, page([for (var i = 1; i <= transactions; i++) transactionJson()])),
        'GET /favorite-recipients': (_) => json(200, page([])),
        'GET /notifications/unread-count': (_) => json(200, {'count': unread}),
      });

  final dock = find.byType(TorvinDock);
  final indicator = find.byKey(const ValueKey('dock-indicator'));
  Finder tab(String label) => find.descendant(of: dock, matching: find.text(label));

  testWidgets('dock pluta 12 od ivica i 8 od dna, visine 68', (tester) async {
    await pumpAt(tester, api(), '/dashboard');

    final bar = tester.getRect(find.descendant(of: dock, matching: find.byType(Container)).first);
    expect(bar, const Rect.fromLTRB(12, 844 - 8 - 68, 800 - 12, 844 - 8));
    expect(tester.getSize(indicator).height, 56);
  });

  testWidgets('podloga klizi do novog taba i uz promjenu ide vibracija, a ponovni dodir ne vibrira', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpAt(tester, api(), '/dashboard');
    // Testovi inače gase animacije (`flutter_test_config.dart`). Uključuju se tek sad, jer se Vin na Početnoj stalno
    // miče; kad se tab promijeni, Početna se ne vidi i njegova animacija stoji
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    await tester.pump();
    final start = tester.getRect(indicator).left;

    await tester.tap(tab('Transakcije'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final midway = tester.getRect(indicator).left;
    await tester.pumpAndSettle();
    final end = tester.getRect(indicator).left;

    expect(midway, greaterThan(start));
    expect(midway, lessThan(end));
    expect(haptics, ['HapticFeedbackType.selectionClick']);

    await tester.tap(tab('Transakcije'));
    await tester.pumpAndSettle();
    expect(haptics, hasLength(1));
  });

  testWidgets('uz Reduce Motion podloga skoči bez klizanja', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpAt(tester, api(), '/dashboard');
    final start = tester.getRect(indicator).left;

    await tester.tap(tab('Transakcije'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    final first = tester.getRect(indicator).left;
    await tester.pumpAndSettle();

    expect(first, greaterThan(start));
    expect(tester.getRect(indicator).left, first);
  });

  testWidgets('čitač ekrana dobija mjesto taba, odabrani tab i broj novih obavijesti', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAt(tester, api(unread: 5), '/dashboard');

    expect(
      tester.getSemantics(find.bySemanticsLabel('Početna, tab 1 od 4')),
      isSemantics(isSelected: true, isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kartice, tab 2 od 4')),
      isSemantics(isSelected: false, isButton: true),
    );
    expect(find.bySemanticsLabel('Obavijesti, 5 novih'), findsOneWidget);
    handle.dispose();
  });

  for (final (count, text) in [(1, '1 nova'), (2, '2 nove'), (11, '11 novih'), (21, '21 nova'), (120, '120 novih')]) {
    testWidgets('obavijesti s $count se čitaju kao "$text"', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAt(tester, api(unread: count), '/dashboard');

      expect(find.bySemanticsLabel('Obavijesti, $text'), findsOneWidget);
      handle.dispose();
    });
  }

  testWidgets('zadnji red liste se skrolom izvuče iznad docka', (tester) async {
    await pumpAt(tester, api(transactions: 20), '/transactions');
    final list = find.byType(ListView).last;

    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();

    final last = tester.getRect(find.byType(TransactionTile).last);
    expect(last.bottom, lessThanOrEqualTo(844 - 8 - 68));
    expect(tester.getRect(list).bottom, 844);
  });

  testWidgets('prazno stanje taba ne zalazi pod dock', (tester) async {
    await pumpAt(tester, api(transactions: 0), '/transactions');

    final action = tester.getRect(find.text('Pošalji novac'));
    expect(action.bottom, lessThan(844 - 8 - 68));
  });

  testWidgets('dok je padajuća lista otvorena u tabu, dock je sakriven i ne prima dodir, a sadržaj se ne pomjera',
      (tester) async {
    await pumpAt(tester, api(), '/standing-orders/new');
    final dropdown = find.byType(DropdownButton<StandingOrderFrequency>);
    final before = tester.getRect(dropdown);

    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    expect(dock.hitTestable(), findsNothing);
    expect(tab('Početna').hitTestable(), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tab('Početna').hitTestable(), findsOneWidget);
    expect(tester.getRect(dropdown), before);
  });

  testWidgets('gradijent je u tijelu okvira, pa ga snackbar prekriva a ne obrnuto', (tester) async {
    await pumpAt(tester, api(), '/dashboard');

    expect(find.ancestor(of: find.byType(DockFade), matching: dock), findsNothing);
    final fade = tester.getRect(find.byType(DockFade));
    expect(fade, const Rect.fromLTRB(0, 844 - 8 - 68 - 54, 800, 844));
  });

  testWidgets('uz otvorenu tastaturu nema gradijenta iznad nje', (tester) async {
    await pumpAt(tester, api(), '/standing-orders/new');
    expect(tester.getSize(find.byType(DockFade)).height, 8 + 68 + 54);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(DockFade)).height, 0);
  });

  testWidgets('slanje novca i dodavanje kartice idu preko cijelog ekrana, a Nazad vraća na tab s dockom',
      (tester) async {
    await pumpAt(tester, api(), '/transactions');

    await tester.tap(find.byTooltip('Pošalji novac'));
    await tester.pumpAndSettle();
    expect(dock, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(dock, findsOneWidget);

    await tester.tap(tab('Kartice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova'));
    await tester.pumpAndSettle();
    expect(dock, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(dock, findsOneWidget);
  });
}
