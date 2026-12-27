import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  testWidgets('valuta stoji u sredini polja, a ne uz gornju ivicu (primjedba 9)', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Form(
          child: AmountField(controller: controller, label: 'Iznos', currency: 'BAM', validator: (_) => null),
        ),
      ),
    ));

    expect(tester.getCenter(find.text('BAM')).dy, closeTo(tester.getCenter(find.byType(TextField)).dy, 0.5));
  });

  testWidgets('X za brisanje je u sredini polja, a ne postoji bez `onClear`', (tester) async {
    final controller = TextEditingController(text: '50,00');
    addTearDown(controller.dispose);
    var cleared = 0;
    Future<void> pump({VoidCallback? onClear}) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Form(
              child: AmountField(
                controller: controller,
                label: 'Iznos',
                currency: 'BAM',
                highlighted: true,
                onClear: onClear,
                validator: (_) => null,
              ),
            ),
          ),
        ));

    await pump(onClear: () => cleared++);
    final field = tester.getRect(find.byType(TextField));
    expect(field.height, 48);
    expect(tester.getCenter(find.byIcon(LucideIcons.x)).dy, closeTo(field.center.dy, 0.5));
    final theme = AppTheme.lightTheme.inputDecorationTheme;
    expect(tester.widget<TextField>(find.byType(TextField)).decoration!.enabledBorder, theme.focusedBorder);
    await tester.tap(find.byTooltip('Obriši iznos'));
    expect(cleared, 1);

    await pump();
    expect(find.byTooltip('Obriši iznos'), findsNothing);
  });
}
