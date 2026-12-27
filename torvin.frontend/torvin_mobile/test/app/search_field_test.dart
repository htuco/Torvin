import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/search_field.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, {TextEditingController? controller, Widget? suffix}) async {
    final searches = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SearchField(
          label: 'Pretraga',
          hint: 'Ime, napomena ili referenca',
          controller: controller,
          suffix: suffix,
          onSearch: searches.add,
        ),
      ),
    ));
    return searches;
  }

  testWidgets('lupa je lijevo od teksta (1o)', (tester) async {
    await pump(tester);

    final field = tester.getRect(find.byType(TextField));
    final icon = tester.getRect(find.byIcon(LucideIcons.search));
    expect(icon.left - field.left, 16);
    expect(icon.right, lessThan(tester.getRect(find.byType(EditableText)).left));
  });

  testWidgets('X se pojavi kad polje ima tekst i briše pretragu odmah, bez zakašnjenja (1r)', (tester) async {
    final searches = await pump(tester);
    expect(find.byTooltip('Obriši pretragu'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Selma');
    await tester.pump(SearchDebounce.delay);
    expect(searches, ['Selma']);
    expect(find.byTooltip('Obriši pretragu'), findsOneWidget);

    await tester.tap(find.byTooltip('Obriši pretragu'));
    await tester.pump();
    expect(searches, ['Selma', '']);
    expect(find.text('Selma'), findsNothing);
    expect(find.byTooltip('Obriši pretragu'), findsNothing);
  });

  testWidgets('X nestane i kad ekran sam obriše tekst ("Ukloni filtere")', (tester) async {
    final controller = TextEditingController(text: 'Selma');
    addTearDown(controller.dispose);
    await pump(tester, controller: controller);
    expect(find.byTooltip('Obriši pretragu'), findsOneWidget);

    controller.clear();
    await tester.pump();
    expect(find.byTooltip('Obriši pretragu'), findsNothing);
  });

  testWidgets('zadato dugme desno (QR) ima prednost nad X', (tester) async {
    await pump(
      tester,
      controller: TextEditingController(text: 'Marko'),
      suffix: IconButton(tooltip: 'Skeniraj QR kod', icon: const Icon(LucideIcons.scanLine), onPressed: () {}),
    );

    expect(find.byTooltip('Skeniraj QR kod'), findsOneWidget);
    expect(find.byTooltip('Obriši pretragu'), findsNothing);
    expect(find.byIcon(LucideIcons.search), findsOneWidget);
  });
}
