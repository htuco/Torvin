import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/appear.dart';

void main() {
  // Testovi inače gase animacije (`flutter_test_config.dart`), pa se ovdje uključuju
  Future<void> pump(WidgetTester tester, {required bool disabled}) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: disabled);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: Appear(child: Text('Sekcija'))),
    ));
  }

  testWidgets('sekcija se pojavi postepeno', (tester) async {
    await pump(tester, disabled: false);
    await tester.pump(const Duration(milliseconds: 50));

    final opacity = tester.widget<Opacity>(find.ancestor(of: find.text('Sekcija'), matching: find.byType(Opacity)));
    expect(opacity.opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
  });

  testWidgets('uz isključene animacije je odmah na mjestu', (tester) async {
    await pump(tester, disabled: true);

    expect(find.ancestor(of: find.text('Sekcija'), matching: find.byType(Opacity)), findsNothing);
  });

  testWidgets('prelaz ekrana mobilne poštuje isključene animacije', (tester) async {
    for (final disabled in [false, true]) {
      await pump(tester, disabled: disabled);
      tester.state<NavigatorState>(find.byType(Navigator)).push(
        MaterialPageRoute<void>(builder: (_) => const Text('Novi ekran')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final fades = find.ancestor(of: find.text('Novi ekran'), matching: find.byType(SlideTransition));
      expect(fades, disabled ? findsNothing : findsWidgets);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    }
  });
}
