import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> pump(WidgetTester tester, ThemeData theme, StatusTone tone) => tester.pumpWidget(
    MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: Scaffold(
        body: Center(
          child: StatusChip(label: 'Aktivna', tone: tone),
        ),
      ),
    ),
  );

  Color textColor(WidgetTester tester) => tester.widget<Text>(find.text('Aktivna')).style!.color!;

  Color dotColor(WidgetTester tester) {
    final dot = tester
        .widgetList<Container>(find.byType(Container))
        .firstWhere((c) => (c.decoration as BoxDecoration?)?.shape == BoxShape.circle);
    return (dot.decoration! as BoxDecoration).color!;
  }

  testWidgets('prikazuje riječ i tačku u boji tona (svijetla tema)', (tester) async {
    await pump(tester, AppTheme.lightTheme, StatusTone.success);

    expect(find.text('Aktivna'), findsOneWidget);
    expect(textColor(tester), TorvinColors.light.successChip);
    expect(dotColor(tester), TorvinColors.light.successDot);
  });

  testWidgets('svaki ton ima svoju boju i u tamnoj temi', (tester) async {
    const dark = TorvinColors.dark;
    final expected = {
      StatusTone.success: dark.successChip,
      StatusTone.warning: dark.warningChip,
      StatusTone.error: dark.errorChip,
      StatusTone.neutral: dark.neutralChip,
    };

    for (final entry in expected.entries) {
      await pump(tester, AppTheme.darkTheme, entry.key);
      expect(textColor(tester), entry.value, reason: entry.key.name);
    }
  });

  testWidgets('neutralna tačka je #90A1B9 u obje teme (DS)', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await pump(tester, theme, StatusTone.neutral);
      expect(dotColor(tester), const Color(0xFF90A1B9));
    }
  });

  group('StatusLabel u redu liste (1o)', () {
    Future<void> pumpLabel(WidgetTester tester, ThemeData theme, StatusTone tone) => tester.pumpWidget(MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
          home: Scaffold(body: Center(child: StatusLabel(label: 'Na čekanju', tone: tone))),
        ));

    testWidgets('tačka 7 i riječ 12/500 bez podloge', (tester) async {
      await pumpLabel(tester, AppTheme.lightTheme, StatusTone.warning);

      final dot = tester
          .widgetList<Container>(find.byType(Container))
          .firstWhere((c) => (c.decoration as BoxDecoration?)?.shape == BoxShape.circle);
      expect(tester.getSize(find.byWidget(dot)), const Size(7, 7));
      final style = tester.widget<Text>(find.text('Na čekanju')).style!;
      expect((style.fontSize, style.fontWeight), (12, FontWeight.w500));
      // Jedina obojena površina je tačka: riječ nema podlogu chipa
      expect(find.descendant(of: find.byType(StatusLabel), matching: find.byType(DecoratedBox)), findsOneWidget);
    });

    testWidgets('riječ je tamniji ton statusa, a neutralna kao chip, u obje teme', (tester) async {
      for (final (theme, colors) in [
        (AppTheme.lightTheme, TorvinColors.light),
        (AppTheme.darkTheme, TorvinColors.dark),
      ]) {
        final expected = {
          StatusTone.success: colors.successText,
          StatusTone.warning: colors.warningText,
          StatusTone.error: colors.errorText,
          StatusTone.neutral: colors.neutralChip,
        };
        for (final entry in expected.entries) {
          await pumpLabel(tester, theme, entry.key);
          expect(tester.widget<Text>(find.text('Na čekanju')).style!.color, entry.value, reason: entry.key.name);
        }
      }
      // Upozorenje u redu 1o je #8F6400, a ne boja riječi u chipu
      expect(TorvinColors.light.warningText, const Color(0xFF8F6400));
    });
  });

  testWidgets('tekstualni status se u uskom prostoru prelomi umjesto da prelije', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const Scaffold(
        body: Center(child: SizedBox(width: 60, child: StatusLabel(label: 'Na čekanju', tone: StatusTone.neutral))),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.text('Na čekanju'), findsOneWidget);
  });
}
