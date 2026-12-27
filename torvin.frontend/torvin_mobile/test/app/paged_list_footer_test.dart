import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/paged_list_footer.dart';

void main() {
  testWidgets('greška sljedeće stranice je kartica iz 1s s naslovom, porukom servera i "Pokušaj"', (tester) async {
    var retried = false;
    const page = PagedList<int>(
      items: [1],
      totalCount: 2,
      page: 1,
      hasMore: true,
      loadMoreError: ApiException(statusCode: 0, message: 'Server nije dostupan.'),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: PagedListFooter(
          page: page,
          title: 'Starije transakcije se nisu učitale',
          onRetry: () => retried = true,
        ),
      ),
    ));

    expect(find.text('Starije transakcije se nisu učitale'), findsOneWidget);
    expect(find.text('Server nije dostupan.'), findsOneWidget);
    expect(find.byIcon(LucideIcons.circleAlert), findsOneWidget);
    final card = tester.widget<Container>(find.ancestor(of: find.byType(Row), matching: find.byType(Container)).first);
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.color, TorvinColors.light.errorTint);
    expect((decoration.border! as Border).top.color, TorvinColors.light.errorBorder);

    await tester.tap(find.text('Pokušaj'));
    expect(retried, isTrue);
  });

  testWidgets('dok stiže sljedeća stranica, kartica skeletona 16 ispod liste, a ne spinner (1s)', (tester) async {
    const page = PagedList<int>(items: [1], totalCount: 2, page: 1, hasMore: true, loadingMore: true);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Column(
          children: [
            const SizedBox(height: 100),
            PagedListFooter(page: page, title: 'Starije transakcije se nisu učitale', onRetry: () {}),
          ],
        ),
      ),
    ));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(SkeletonRow), findsNWidgets(2));
    expect(tester.getTopLeft(find.byType(SkeletonPanel)).dy, 100 + AppConstants.spacingMD);
  });

  testWidgets('kartica greške je 16 ispod liste (1s)', (tester) async {
    const page = PagedList<int>(
      items: [1],
      totalCount: 2,
      page: 1,
      hasMore: true,
      loadMoreError: ApiException(statusCode: 0, message: 'Server nije dostupan.'),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Column(
          children: [
            const SizedBox(height: 100),
            PagedListFooter(page: page, title: 'Starije transakcije se nisu učitale', onRetry: () {}),
          ],
        ),
      ),
    ));

    final card = find.ancestor(of: find.text('Pokušaj'), matching: find.byType(Container)).last;
    expect(tester.getTopLeft(card).dy, 100 + AppConstants.spacingMD);
  });
}
