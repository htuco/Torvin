import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget note, {ThemeData? theme}) => tester.pumpWidget(MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        themeAnimationDuration: Duration.zero,
        home: Scaffold(body: note),
      ));

  testWidgets('savjet bez podloge (1l): ikona primarna, 10 do teksta 13/18 u boji neutralnog teksta', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await pump(tester, const InfoNote.plain('Novac stiže odmah.'), theme: theme);

      final colors = theme.extension<TorvinColors>()!;
      final text = tester.widget<Text>(find.text('Novac stiže odmah.'));
      expect(text.style?.fontSize, 13);
      expect(text.style?.color, colors.neutralChip);
      final icon = find.byIcon(LucideIcons.info);
      expect(tester.widget<Icon>(icon).color, theme.colorScheme.primary);
      expect(tester.getRect(icon).right + AppConstants.hintIconGap, tester.getRect(find.text('Novac stiže odmah.')).left);
      expect(find.byType(Container), findsNothing);
    }
  });

  testWidgets('obično objašnjenje ostaje na sivoj podlozi', (tester) async {
    await pump(tester, const InfoNote('Primalac je već među omiljenim.'));

    final box = tester.widget<Container>(find.byType(Container));
    expect((box.decoration! as BoxDecoration).color, AppTheme.lightTheme.colorScheme.surfaceContainerHigh);
  });

  testWidgets('savjet bez podloge može imati drugu ikonu (rok poništenja u 1p ima sat)', (tester) async {
    await pump(tester, const InfoNote.plain('Poništenje možete zatražiti do 20.12.2026, 10:15.', icon: LucideIcons.clock));

    expect(find.byIcon(LucideIcons.clock), findsOneWidget);
    expect(find.byIcon(LucideIcons.info), findsNothing);
  });
}
