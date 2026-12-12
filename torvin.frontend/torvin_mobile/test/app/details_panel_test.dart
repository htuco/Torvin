import 'package:flutter/material.dart';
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

  testWidgets('redovi podataka imaju svjetliji razdjelnik od liste, u obje teme', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await pump(tester, const DetailsPanel(children: rows), theme);
      expect(tester.widget<Divider>(find.byType(Divider)).color, theme.colorScheme.surfaceContainerHigh);

      await pump(tester, const DetailsPanel.list(children: rows), theme);
      expect(tester.widget<Divider>(find.byType(Divider)).color, theme.extension<TorvinColors>()!.listDivider);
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
