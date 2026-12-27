import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  testWidgets('"Sve ›" ima strelicu 14 s razmakom 2 od teksta, a bez akcije se ne prikazuje', (tester) async {
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: SectionHeader(title: 'Moje kartice', onSeeAll: () => opened = true)),
    ));

    final arrow = tester.widget<Icon>(find.byIcon(LucideIcons.chevronRight));
    expect(arrow.size, AppConstants.seeAllIconSize);
    final textRight = tester.getTopRight(find.text('Sve')).dx;
    final arrowLeft = tester.getTopLeft(find.byIcon(LucideIcons.chevronRight)).dx;
    expect(arrowLeft - textRight, AppConstants.seeAllIconGap);

    await tester.tap(find.text('Sve'));
    expect(opened, isTrue);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SectionHeader(title: 'Usluge')),
    ));
    expect(find.text('Sve'), findsNothing);
  });
}
