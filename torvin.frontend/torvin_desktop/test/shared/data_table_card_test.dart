import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/data_table_card.dart';
import 'package:torvin_desktop/shared/master_detail_layout.dart';

Future<void> pumpTable(WidgetTester tester, Widget table) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.desktopLightTheme, home: Scaffold(body: table)));
}

void main() {
  group('stranice paginacije', () {
    test('prva i zadnja se uvijek vide, oko trenutne po jedna, a preskok je "…"', () {
      expect(TablePagination.visiblePages(1, 1), [1]);
      expect(TablePagination.visiblePages(1, 3), [1, 2, 3]);
      expect(TablePagination.visiblePages(1, 387), [1, 2, null, 387]);
      expect(TablePagination.visiblePages(5, 387), [1, null, 4, 5, 6, null, 387]);
      expect(TablePagination.visiblePages(387, 387), [1, null, 386, 387]);
    });
  });

  testWidgets('tabela crta zaglavlje i redove, a klik na red ga bira', (tester) async {
    String? tapped;
    await pumpTable(
      tester,
      DataTableCard<String>(
        columns: const [TableColumn('Korisnik', flex: 2), TableColumn('Iznos', alignEnd: true)],
        rows: const ['Amra', 'Marko'],
        cells: (row) => [Text(row), Text('$row iznos')],
        isSelected: (row) => row == 'Marko',
        onRowTap: (row) => tapped = row,
        pagination: TablePagination(page: 1, pageSize: 10, totalCount: 2, onPage: (_) {}),
      ),
    );

    expect(find.text('Korisnik'), findsOneWidget);
    expect(find.text('Marko iznos'), findsOneWidget);
    expect(find.text('Prikazano 1–2 od 2'), findsOneWidget);

    final selected = tester.widget<Material>(
      find.ancestor(of: find.text('Marko'), matching: find.byType(Material)).first,
    );
    expect(selected.color, AppTheme.desktopLightTheme.colorScheme.primaryContainer);

    await tester.tap(find.text('Amra'));
    expect(tapped, 'Amra');
  });

  testWidgets('placeholder stoji umjesto redova, a zaglavlje ostaje bez paginacije', (tester) async {
    await pumpTable(
      tester,
      DataTableCard<String>(
        columns: const [TableColumn('Korisnik')],
        rows: const [],
        cells: (row) => [Text(row)],
        pagination: TablePagination(page: 1, pageSize: 10, totalCount: 0, onPage: (_) {}),
        placeholder: const Center(child: Text('Nema podataka')),
      ),
    );

    expect(find.text('Korisnik'), findsOneWidget);
    expect(find.text('Nema podataka'), findsOneWidget);
    expect(find.byType(TablePagination), findsNothing);
  });

  testWidgets('paginacija prikazuje opseg s tačkom za hiljade i mijenja stranicu', (tester) async {
    final pages = <int>[];
    await pumpTable(
      tester,
      Align(
        alignment: Alignment.bottomCenter,
        child: TablePagination(page: 1, pageSize: 9, totalCount: 3482, onPage: pages.add),
      ),
    );

    expect(find.text('Prikazano 1–9 od 3.482'), findsOneWidget);
    expect(find.text('387'), findsOneWidget);
    expect(find.text('…'), findsOneWidget);

    // Na prvoj stranici "Prethodna" ne radi ništa
    await tester.tap(find.byTooltip('Prethodna stranica'));
    await tester.tap(find.text('2'));
    await tester.tap(find.byTooltip('Sljedeća stranica'));
    await tester.tap(find.text('387'));
    expect(pages, [2, 2, 387]);
  });

  testWidgets('master-details: bez odabira lista je cijele širine, s odabirom panel je širok 432', (tester) async {
    await pumpTable(tester, const MasterDetailLayout(master: Placeholder()));
    expect(find.byType(Placeholder), findsOneWidget);

    await pumpTable(tester, const MasterDetailLayout(master: Placeholder(), detail: Text('Detalji')));
    final panel = tester.getSize(find.ancestor(of: find.text('Detalji'), matching: find.byType(SizedBox)).first);
    expect(panel.width, AppConstants.detailsPanelWidth);
  });
}
