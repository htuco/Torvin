import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool busy}) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Center(
            child: SubmitButton(label: 'Nastavi', busy: busy, icon: LucideIcons.arrowRight, onPressed: () {}),
          ),
        ),
      ));

  testWidgets('ikona stoji 8 iza teksta (1k)', (tester) async {
    await pump(tester, busy: false);

    final icon = tester.getRect(find.byIcon(LucideIcons.arrowRight));
    expect(icon.size, const Size(18, 18));
    expect(icon.left - tester.getRect(find.text('Nastavi')).right, 8);
  });

  testWidgets('dok zahtjev traje, dugme ne reaguje, ali ostaje glavno: indikator, razmak 8 i tekst (DS)', (tester) async {
    await pump(tester, busy: true);

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    final scheme = AppTheme.lightTheme.colorScheme;
    expect(button.style!.backgroundColor!.resolve({WidgetState.disabled}), scheme.primary);
    expect(button.style!.side!.resolve({WidgetState.disabled}), BorderSide.none);

    // DS: `loader-circle` 18 koji se okreće, a ne Materialov prsten
    final loader = find.byIcon(LucideIcons.loaderCircle);
    expect(find.ancestor(of: loader, matching: find.byType(RotationTransition)), findsOneWidget);
    expect(tester.getSize(loader), const Size(18, 18));
    expect(tester.getRect(find.text('Nastavi')).left - tester.getRect(loader).right, 8);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(LucideIcons.arrowRight), findsNothing);
  });

  testWidgets('završna akcija ima ikonu 8 ispred teksta ("Pošalji", DS)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Center(
          child: SubmitButton(
            label: 'Pošalji zahtjev',
            busy: false,
            icon: LucideIcons.send,
            iconAlignment: IconAlignment.start,
            onPressed: () {},
          ),
        ),
      ),
    ));

    final icon = tester.getRect(find.byIcon(LucideIcons.send));
    expect(tester.getRect(find.text('Pošalji zahtjev')).left - icon.right, 8);
  });
}
