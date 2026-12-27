import 'package:material_ui/material_ui.dart';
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

  testWidgets('akcija bez onAction je onemogućena, a razlog stoji ispod nje', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const Scaffold(
        body: EmptyState.screen(
          icon: LucideIcons.send,
          title: 'Za slanje je potrebna kartica',
          message: 'Novac se šalje s aktivne kartice.',
          actionLabel: 'Dodaj virtuelnu karticu',
          actionNote: 'Možete imati najviše 5 kartica.',
        ),
      ),
    ));

    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(find.widgetWithText(InfoNote, 'Možete imati najviše 5 kartica.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(InfoNote)).dy,
      tester.getBottomLeft(find.byType(FilledButton)).dy + AppConstants.spacingSM,
    );
  });

  group('preko cijelog ekrana (1i, 1j, 1n, 1r)', () {
    const message = 'Novac se šalje s virtuelne kartice. Dodajte karticu ili aktivirajte postojeću karticu.';

    Future<void> pumpScreen(WidgetTester tester, Widget state) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: SizedBox(width: 390, height: 500, child: state)),
        ));

    TextStyle style(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style!;

    testWidgets('naslov 20/28, poruka 15/22 do 280, razmaci 16 i 12, glavno dugme 20 ispod i "+"', (tester) async {
      await pumpScreen(
        tester,
        EmptyState.screen(
          icon: LucideIcons.send,
          title: 'Za slanje je potrebna kartica',
          message: message,
          actionLabel: 'Dodaj virtuelnu karticu',
          actionIcon: LucideIcons.plus,
          onAction: () {},
        ),
      );

      final title = style(tester, 'Za slanje je potrebna kartica');
      expect((title.fontSize, title.fontSize! * title.height!, title.fontWeight), (20, 28, FontWeight.w600));
      final body = style(tester, message);
      expect((body.fontSize, body.fontSize! * body.height!), (15, 22));
      expect(tester.getSize(find.text(message)).width, lessThanOrEqualTo(280));

      final icon = tester.getRect(find.byIcon(LucideIcons.send).first);
      final titleRect = tester.getRect(find.text('Za slanje je potrebna kartica'));
      final messageRect = tester.getRect(find.text(message));
      final button = tester.getRect(find.byType(FilledButton));
      expect(titleRect.top - (icon.center.dy + AppConstants.emptyIconBox / 2), 16);
      expect(messageRect.top - titleRect.bottom, 12);
      expect(button.top - messageRect.bottom, 20);
      expect(find.descendant(of: find.byType(FilledButton), matching: find.byIcon(LucideIcons.plus)), findsOneWidget);
    });

    testWidgets('dvije akcije admina su iste visine 40, 12 jedna od druge (2b)', (tester) async {
      var opened = 0;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: EmptyState.screen(
            icon: LucideIcons.chartColumn,
            title: 'Još nema prometa',
            message: 'Lista se popuni s prvom transakcijom.',
            actionLabel: 'Otvori Korisnike',
            actionStyle: EmptyStateAction.adminPrimary,
            onAction: () {},
            secondaryLabel: 'Podesi ref. podatke',
            secondaryIcon: LucideIcons.database,
            onSecondary: () => opened++,
          ),
        ),
      ));

      final main = tester.getRect(find.byType(FilledButton));
      final secondary = tester.getRect(find.byType(OutlinedButton));
      expect((main.height, secondary.height), (40, 40));
      expect(secondary.top, main.top);
      expect(secondary.left - main.right, 12);
      expect(find.descendant(of: find.byType(OutlinedButton), matching: find.byIcon(LucideIcons.database)), findsOneWidget);

      await tester.tap(find.byType(OutlinedButton));
      expect(opened, 1);
    });

    testWidgets('obrubljena akcija je 16 ispod poruke, a sadržaj je podignut donjim razmakom', (tester) async {
      await pumpScreen(
        tester,
        EmptyState.screen(
          icon: LucideIcons.searchX,
          title: 'Nema rezultata',
          message: 'Pokušajte s drugim periodom.',
          actionLabel: 'Ukloni filtere',
          actionStyle: EmptyStateAction.outlined,
          onAction: () {},
        ),
      );

      final messageRect = tester.getRect(find.text('Pokušajte s drugim periodom.'));
      // Vidljivo dugme je 44, bez dodirne površine 48 koja bi ga spustila
      expect(tester.getSize(find.byType(OutlinedButton)).height, AppConstants.secondaryActionHeight);
      expect(tester.getRect(find.byType(OutlinedButton)).top - messageRect.bottom, 16);
      final column = tester.getRect(find.byType(Column).first);
      // Sadržaj je centriran u visini umanjenoj za donji razmak 64 (1r)
      expect(column.center.dy, closeTo((500 - AppConstants.screenStateBottomInsetLarge) / 2, 0.5));
    });

    testWidgets('greška ima server-crash 28 u kvadratu 64, naslov 20/28 i dugme 48 (1j)', (tester) async {
      await pumpScreen(
        tester,
        ErrorState.screen(title: 'Kartice se nisu učitale', message: 'Server ne odgovara.', onRetry: () {}),
      );

      expect(tester.widget<Icon>(find.byIcon(LucideIcons.serverCrash)).size, 28);
      // Ikona puni kvadrat 64 u kojem je centrirana
      expect(tester.getSize(find.byIcon(LucideIcons.serverCrash)), const Size(64, 64));
      expect(style(tester, 'Kartice se nisu učitale').fontSize, 20);
      expect(style(tester, 'Server ne odgovara.').fontSize, 15);
      expect(tester.getSize(find.byType(OutlinedButton)).height, AppConstants.buttonHeight);
      final column = tester.getRect(find.byType(Column).first);
      expect(column.center.dy, closeTo((500 - AppConstants.screenStateBottomInset) / 2, 0.5));
    });

    testWidgets('podrazumijevana stanja ostaju kao u DS-u (sekcija ekrana)', (tester) async {
      await pumpScreen(tester, ErrorState(message: 'Server ne odgovara.', onRetry: () {}));

      expect(find.byIcon(LucideIcons.circleAlert), findsOneWidget);
      expect(style(tester, ErrorState.defaultTitle).fontSize, 16);
      expect(style(tester, 'Server ne odgovara.').fontSize, 14);
    });

    testWidgets('"Pokušaj ponovo" u sekciji je malo dugme (DS: 40, tekst 14, ikona 14), a preko ekrana 48', (tester) async {
      double textSize() => DefaultTextStyle.of(tester.element(find.text('Pokušaj ponovo'))).style.fontSize!;

      await pumpScreen(tester, ErrorState(message: 'Server ne odgovara.', onRetry: () {}));
      expect(tester.getSize(find.byType(OutlinedButton)).height, AppConstants.compactButtonHeight);
      expect(tester.getSize(find.byIcon(LucideIcons.rotateCcw)), const Size(14, 14));
      expect(textSize(), 14);

      Color? overlay() =>
          tester.widget<OutlinedButton>(find.byType(OutlinedButton)).style!.overlayColor!.resolve({WidgetState.pressed});
      expect(overlay(), Colors.transparent);
      // DS "Sekundarno": pod mišem tint primarne, inače boja kartice
      final scheme = AppTheme.lightTheme.colorScheme;
      final background = tester.widget<OutlinedButton>(find.byType(OutlinedButton)).style!.backgroundColor!;
      expect(background.resolve({WidgetState.hovered}), scheme.primaryContainer);
      expect(background.resolve({}), scheme.surfaceContainerLowest);

      await pumpScreen(tester, ErrorState.screen(message: 'Server ne odgovara.', onRetry: () {}));
      expect(overlay(), Colors.transparent);
      expect(tester.getSize(find.byType(OutlinedButton)).height, AppConstants.buttonHeight);
      expect(tester.getSize(find.byIcon(LucideIcons.rotateCcw)), const Size(18, 18));
      expect(textSize(), 15);
    });
  });
}
