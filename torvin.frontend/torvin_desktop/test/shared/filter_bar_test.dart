import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/filter_bar.dart';

Future<void> pumpBar(WidgetTester tester, List<Widget> children) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.desktopLightTheme,
    home: Scaffold(body: FilterBar(children: children)),
  ));
}

void main() {
  testWidgets('pretraga čeka 300 ms poslije zadnjeg slova, a X briše odmah', (tester) async {
    final searches = <String>[];
    await pumpBar(tester, [Expanded(child: FilterSearchField(hint: 'Pretraga', onSearch: searches.add))]);

    await tester.enterText(find.byType(TextField), ' amra ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(searches, isEmpty);

    await tester.pump(const Duration(milliseconds: 100));
    expect(searches, ['amra']);

    await tester.tap(find.byTooltip('Obriši pretragu'));
    await tester.pump();
    expect(searches, ['amra', '']);
    expect(find.byTooltip('Obriši pretragu'), findsNothing);
  });

  testWidgets('kad ekran obriše tekst, pretraga koja još čeka se otkaže', (tester) async {
    final searches = <String>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpBar(tester, [
      Expanded(child: FilterSearchField(controller: controller, hint: 'Pretraga', onSearch: searches.add)),
    ]);

    await tester.enterText(find.byType(TextField), 'amra');
    await tester.pump(const Duration(milliseconds: 100));
    controller.clear();
    await tester.pump(FilterSearchField.delay);

    expect(searches, isEmpty);
  });

  testWidgets('pretraga ne prima više od 100 znakova, kao server', (tester) async {
    await pumpBar(tester, [Expanded(child: FilterSearchField(hint: 'Pretraga', onSearch: (_) {}))]);

    await tester.enterText(find.byType(TextField), 'a' * 120);
    await tester.pump(FilterSearchField.delay);

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text.length, FilterSearchField.maxLength);
  });

  testWidgets('padajuća lista vraća izbor, i "Svi" kao null', (tester) async {
    String? chosen = 'x';
    await pumpBar(tester, [
      FilterDropdown<String?>(
        width: 160,
        value: null,
        items: const [
          DropdownMenuItem(value: null, child: Text('Svi statusi')),
          DropdownMenuItem(value: 'pending', child: Text('Na čekanju')),
        ],
        onChanged: (value) => chosen = value,
      ),
    ]);

    await tester.tap(find.text('Svi statusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Na čekanju').last);
    await tester.pumpAndSettle();
    expect(chosen, 'pending');
  });

  testWidgets('period pokazuje "Svi datumi" ili odabrane dane, a X ga briše', (tester) async {
    DateTimeRange? changed = DateTimeRange(start: DateTime(2026), end: DateTime(2026));
    await pumpBar(tester, [
      FilterPeriodField(
        width: 260,
        period: DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 5)),
        onChanged: (value) => changed = value,
      ),
    ]);

    expect(find.text('01.12.2026 – 05.12.2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Obriši period'));
    expect(changed, isNull);

    await pumpBar(tester, [FilterPeriodField(width: 260, period: null, onChanged: (_) {})]);
    expect(find.text(FilterPeriodField.emptyLabel), findsOneWidget);
    expect(find.byTooltip('Obriši period'), findsNothing);
  });
}
