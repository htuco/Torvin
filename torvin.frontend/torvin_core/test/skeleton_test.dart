import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  // Tema se mijenja bez animacije, da drugi `pump` odmah ima boje nove teme
  Future<void> pump(WidgetTester tester, Widget child, {ThemeData? theme}) => tester.pumpWidget(MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        themeAnimationDuration: Duration.zero,
        home: Scaffold(body: child),
      ));

  /// Boje svih sivih površina skeletona, redom kojim se crtaju.
  List<Color> barColors(WidgetTester tester) => tester
      .widgetList<Container>(find.descendant(of: find.byType(SkeletonRow), matching: find.byType(Container)))
      .map((c) => (c.decoration! as BoxDecoration).color!)
      .toList();

  testWidgets('red ima kvadrat 40, linije 12 i 10 s razmakom 6 i iznos 12 (DS)', (tester) async {
    await pump(tester, const SkeletonRow());

    final bars = tester
        .widgetList<Container>(find.descendant(of: find.byType(SkeletonRow), matching: find.byType(Container)))
        .map((c) => tester.getRect(find.byWidget(c)))
        .toList();
    final (square, title, subtitle, amount) = (bars[0], bars[1], bars[2], bars[3]);
    expect(square.size, const Size(40, 40));
    expect(title.height, 12);
    expect(subtitle.height, 10);
    expect(subtitle.top - title.bottom, 6);
    expect(amount.size, const Size(64, 12));
  });

  testWidgets('drugi red ima druge širine, da redovi ne izgledaju isto', (tester) async {
    await pump(tester, const SkeletonRow(index: 1));

    final amount = tester
        .widgetList<Container>(find.descendant(of: find.byType(SkeletonRow), matching: find.byType(Container)))
        .last;
    expect(tester.getSize(find.byWidget(amount)).width, 56);
  });

  testWidgets('pune boje iz dizajna u obje teme: jača je ivica teme, slabija muted', (tester) async {
    await pump(tester, const SkeletonRow());
    expect(barColors(tester), const [Color(0xFFE2E8F0), Color(0xFFE2E8F0), Color(0xFFF1F5F9), Color(0xFFE2E8F0)]);

    await pump(tester, const SkeletonRow(), theme: AppTheme.darkTheme);
    expect(barColors(tester), const [Color(0xFF404040), Color(0xFF404040), Color(0xFF27272A), Color(0xFF404040)]);
  });

  testWidgets('bez animacije i providnosti', (tester) async {
    await pump(tester, const SkeletonList(blocks: 1));

    Finder inside(Type type) => find.descendant(of: find.byType(SkeletonList), matching: find.byType(type));
    expect(inside(Opacity), findsNothing);
    expect(inside(FadeTransition), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('lista na niskom ekranu se odreže, ne prelije, i čitač ekrana čuje "Učitavanje"', (tester) async {
    tester.view.physicalSize = const Size(390, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pump(tester, const SkeletonList(rows: 10, blocks: 1));

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Učitavanje'), findsOneWidget);
  });

  testWidgets('sljedeća stranica je kartica s dva reda (1s)', (tester) async {
    await pump(tester, const SkeletonPanel());

    expect(find.byType(SkeletonRow), findsNWidgets(2));
    expect(find.bySemanticsLabel('Učitavanje'), findsOneWidget);
  });

  testWidgets('blokovi zadate veličine stoje lijevo, prije redova (npr. kartice 300 × 190)', (tester) async {
    await pump(tester, const SkeletonList(rows: 1, blocks: 2, blockWidth: 300, blockHeight: 190, gap: 16));

    final blocks = find.byType(SkeletonBlock);
    expect(blocks, findsNWidgets(2));
    expect(tester.getSize(blocks.first), const Size(300, 190));
    expect(tester.getTopLeft(blocks.first).dx, 0);
    expect(tester.getTopLeft(blocks.last).dy - tester.getBottomLeft(blocks.first).dy, 16);
    expect(tester.getTopLeft(find.byType(SkeletonRow)).dy, greaterThan(tester.getBottomLeft(blocks.last).dy));
  });
}
