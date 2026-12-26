import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> show(WidgetTester tester, {required ThemeData theme, bool isError = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTorvinSnackBar(context, 'Podaci su sačuvani.', isError: isError),
            child: const Text('Sačuvaj'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();
  }

  BoxDecoration toast(WidgetTester tester) => tester
      .widget<Container>(find.ancestor(of: find.text('Podaci su sačuvani.'), matching: find.byType(Container)).first)
      .decoration! as BoxDecoration;

  for (final (name, theme, colors) in [
    ('svijetloj', AppTheme.lightTheme, TorvinColors.light),
    ('tamnoj', AppTheme.darkTheme, TorvinColors.dark),
  ]) {
    testWidgets('u $name temi toast je tamna pločica sa zelenom kvačicom', (tester) async {
      await show(tester, theme: theme);

      expect(toast(tester).color, colors.toast);
      expect(toast(tester).borderRadius, BorderRadius.circular(AppConstants.radiusToast));
      expect(find.byIcon(LucideIcons.check), findsOneWidget);
      expect(find.byIcon(LucideIcons.triangleAlert), findsNothing);
    });
  }

  testWidgets('greška ima znak upozorenja umjesto kvačice', (tester) async {
    await show(tester, theme: AppTheme.lightTheme, isError: true);

    expect(find.byIcon(LucideIcons.triangleAlert), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsNothing);
  });

  testWidgets('na širokom ekranu toast nije širi od 420', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester, theme: AppTheme.desktopLightTheme);

    final box = find.ancestor(of: find.text('Podaci su sačuvani.'), matching: find.byType(Container)).first;
    expect(tester.getSize(box).width, AppConstants.toastMaxWidth);
  });
}
