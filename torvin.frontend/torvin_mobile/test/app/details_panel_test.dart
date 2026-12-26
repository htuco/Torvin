import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/details_panel.dart';

void main() {
  // MaterialApp animira promjenu teme, pa se boje čitaju tek kad animacija završi
  Future<void> pump(WidgetTester tester, Widget panel, ThemeData theme) async {
    await tester.pumpWidget(MaterialApp(theme: theme, home: Scaffold(body: panel)));
    await tester.pumpAndSettle();
  }

  const rows = [Text('Prvi'), Text('Drugi')];

  testWidgets('razdjelnik je svijetao i uvučen 16 s obje strane, u obje teme (v3 §1)', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      for (final panel in const [DetailsPanel(children: rows), DetailsPanel.list(children: rows)]) {
        await pump(tester, panel, theme);
        final divider = tester.widget<Divider>(find.byType(Divider));

        expect(divider.color, theme.colorScheme.surfaceContainerHigh);
        expect((divider.indent, divider.endIndent), (AppConstants.spacingMD, AppConstants.spacingMD));
      }
    }
  });

  testWidgets('panel ima sjenu kartice iz DS-a', (tester) async {
    await pump(tester, const DetailsPanel(children: rows), AppTheme.lightTheme);

    final box = tester.widget<DecoratedBox>(
      find.ancestor(of: find.byType(Material).last, matching: find.byType(DecoratedBox)).first,
    );
    expect((box.decoration as BoxDecoration).boxShadow, [AppConstants.cardShadow]);
  });
}
