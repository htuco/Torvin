import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> pump(WidgetTester tester, EmptyStateAction style) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: EmptyState(
            icon: LucideIcons.inbox,
            title: 'Nema rezultata',
            message: 'Pokušajte s drugim periodom.',
            actionLabel: 'Akcija',
            onAction: () {},
            actionStyle: style,
          ),
        ),
      ));

  double fontSize(WidgetTester tester) => tester.widget<Text>(find.text('Akcija')).style?.fontSize ??
      DefaultTextStyle.of(tester.element(find.text('Akcija'))).style.fontSize!;

  testWidgets('glavna akcija je dugme 48 s tekstom 15 (1i, 1n)', (tester) async {
    await pump(tester, EmptyStateAction.primary);

    expect(tester.getSize(find.byType(FilledButton)).height, AppConstants.buttonHeight);
    expect(fontSize(tester), 15);
  });

  testWidgets('"Ukloni filtere" je obrubljeno dugme 44, a kompaktna akcija 40, obje s tekstom 14', (tester) async {
    await pump(tester, EmptyStateAction.outlined);
    final outlined = tester.widget<OutlinedButton>(find.byType(OutlinedButton)).style!;
    expect(outlined.minimumSize!.resolve({})!.height, AppConstants.secondaryActionHeight);
    expect(fontSize(tester), 14);

    await pump(tester, EmptyStateAction.compact);
    final compact = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    expect(compact.minimumSize!.resolve({})!.height, AppConstants.compactButtonHeight);
    expect(fontSize(tester), 14);
  });
}
