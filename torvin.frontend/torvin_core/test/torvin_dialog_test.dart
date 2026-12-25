import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  /// Otvara potvrdni dijalog dugmetom i vraća ono što je dijalog vratio, kad se zatvori.
  Future<List<bool>> pump(WidgetTester tester, {bool destructive = false}) async {
    final results = <bool>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(await showConfirmDialog(
              context,
              title: 'Blokirati karticu •••• 4821?',
              message: 'Blokirana kartica ne može slati ni primati novac.',
              confirmLabel: 'Blokiraj',
              destructive: destructive,
            )),
            child: const Text('Otvori'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Otvori'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('prikazuje naslov i poruku, a potvrda vraća true', (tester) async {
    final results = await pump(tester);

    expect(find.text('Blokirati karticu •••• 4821?'), findsOneWidget);
    expect(find.text('Blokirana kartica ne može slati ni primati novac.'), findsOneWidget);

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    expect(results, [true]);
    expect(find.text('Blokirati karticu •••• 4821?'), findsNothing);
  });

  testWidgets('"Odustani" i X vraćaju false', (tester) async {
    final results = await pump(tester);
    await tester.tap(find.text('Odustani'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Otvori'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();

    expect(results, [false, false]);
  });

  testWidgets('ekran iza se zatamni filterom svjetline, bez providnog sloja', (tester) async {
    await pump(tester);

    final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    expect(filter.filter, isA<ColorFilter>());
    // Zatamnjenje nije prozirna boja pozadine dijaloga, nego filter iznad
    for (final barrier in tester.widgetList<ModalBarrier>(find.byType(ModalBarrier))) {
      expect(barrier.color, anyOf(isNull, Colors.transparent));
    }
  });

  testWidgets('dugme potvrde može imati ikonu ispred teksta (1l)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TorvinDialog(
          icon: LucideIcons.send,
          title: 'Poslati 120,00 BAM?',
          confirmLabel: 'Potvrdi i pošalji',
          confirmIcon: LucideIcons.shieldCheck,
          onConfirm: () {},
        ),
      ),
    ));

    final button = find.byType(FilledButton);
    final icon = find.descendant(of: button, matching: find.byIcon(LucideIcons.shieldCheck));
    expect(icon, findsOneWidget);
    expect(tester.getSize(icon), const Size(18, 18));
    expect(tester.getRect(icon).right + 8, tester.getRect(find.text('Potvrdi i pošalji')).left);
  });

  testWidgets('dugmad jedno ispod drugog (1l): potvrda 48 preko cijele širine, ispod tekstualno 44', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TorvinDialog(
          icon: LucideIcons.send,
          title: 'Poslati 120,00 BAM?',
          confirmLabel: 'Potvrdi i pošalji',
          cancelLabel: 'Uredi',
          stackedActions: true,
          onConfirm: () {},
        ),
      ),
    ));

    final confirm = tester.getRect(find.byType(FilledButton));
    final cancel = tester.getRect(find.widgetWithText(TextButton, 'Uredi'));
    expect(confirm.height, AppConstants.buttonHeight);
    expect(cancel.height, AppConstants.secondaryActionHeight);
    expect(cancel.top, confirm.bottom + AppConstants.spacingSM);
    expect(cancel.width, confirm.width);
    expect(find.text('Odustani'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('potvrda je u primarnoj boji, a s destructive u boji greške', (tester) async {
    final scheme = AppTheme.lightTheme.colorScheme;
    ButtonStyle? confirmStyle(WidgetTester tester) => tester
        .widget<FilledButton>(find.ancestor(of: find.text('Blokiraj'), matching: find.byType(FilledButton)))
        .style;

    // Bez vlastitog stila dugme uzima primarnu boju iz teme
    await pump(tester);
    expect(confirmStyle(tester), isNull);

    await tester.tap(find.text('Odustani'));
    await tester.pumpAndSettle();
    await pump(tester, destructive: true);
    expect(confirmStyle(tester)!.backgroundColor!.resolve({}), scheme.error);
  });

  testWidgets('nepovratna potvrda je u boji greške, bez providnog sloja pri pritisku', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TorvinDialog(
          icon: LucideIcons.triangleAlert,
          title: 'Prijaviti karticu?',
          confirmLabel: 'Prijavi',
          destructive: true,
          onConfirm: () {},
        ),
      ),
    ));

    final style = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    expect(style.overlayColor!.resolve({WidgetState.pressed}), Colors.transparent);
    expect(style.backgroundColor!.resolve({}), AppTheme.lightTheme.colorScheme.error);
  });

  testWidgets('dok zahtjev traje, potvrda ima indikator, a X, "Odustani", Nazad i klik van ga ne zatvaraju',
      (tester) async {
    var confirmed = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTorvinDialog<void>(
              context,
              builder: (_) => TorvinDialog(
                icon: LucideIcons.circleX,
                destructive: true,
                title: 'Odbiti zahtjev?',
                confirmLabel: 'Odbij',
                onConfirm: () => confirmed++,
                busy: true,
              ),
            ),
            child: const Text('Otvori'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Otvori'));
    // Indikator se stalno okreće, pa `pumpAndSettle` ne bi završio
    await tester.pump(const Duration(milliseconds: 500));

    final confirm =
        tester.widget<FilledButton>(find.ancestor(of: find.text('Odbij'), matching: find.byType(FilledButton)));
    expect(confirm.onPressed, isNull);
    // Ostaje u boji greške, a ne sivo onemogućeno
    expect(confirm.style!.backgroundColor!.resolve({WidgetState.disabled}), AppTheme.lightTheme.colorScheme.error);
    expect(find.byType(ButtonLoader), findsOneWidget);

    await tester.tap(find.text('Odbij'), warnIfMissed: false);
    await tester.tap(find.byTooltip('Zatvori'), warnIfMissed: false);
    await tester.tap(find.text('Odustani'), warnIfMissed: false);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Odbiti zahtjev?'), findsOneWidget);
    expect(confirmed, 0);
  });

  testWidgets('sheet (1q) stoji na dnu preko cijele širine, s uglovima 24 i ručicom 40×5, a klik van ga zatvara',
      (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      String? result = 'otvoreno';
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await showTorvinSheet<String>(context, builder: (_) => const Text('Zahtjev za poništenje')),
              child: const Text('Otvori'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Otvori'));
      await tester.pumpAndSettle();

      final screen = tester.getSize(find.byType(Scaffold));
      final sheet = find.ancestor(of: find.text('Zahtjev za poništenje'), matching: find.byType(Container)).last;
      final rect = tester.getRect(sheet);
      expect(rect.bottom, screen.height);
      expect(rect.width, screen.width);
      final decoration = tester.widget<Container>(sheet).decoration! as BoxDecoration;
      expect(decoration.color, theme.colorScheme.surfaceContainerLowest);
      expect(decoration.borderRadius, const BorderRadius.vertical(top: Radius.circular(24)));

      final handle = find.descendant(
        of: sheet,
        matching: find.byWidgetPredicate((widget) => widget is Container && widget.constraints?.maxWidth == 40),
      );
      expect(tester.getSize(handle), const Size(40, 5));
      expect((tester.widget<Container>(handle).decoration! as BoxDecoration).color,
          theme.colorScheme.outline);
      expect(tester.getRect(handle).top - rect.top, 12);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Zahtjev za poništenje'), findsNothing);
      expect(result, isNull);
    }
  });

  testWidgets('forma ima samo X i glavno dugme, a ostali dijalozi dva izbora', (tester) async {
    Future<void> pump(Widget dialog) => tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: Center(child: dialog))),
    );
    TorvinDialog dialog({bool isForm = false}) => TorvinDialog(
      icon: LucideIcons.pencil,
      title: 'Nadimak',
      confirmLabel: 'Sačuvaj',
      isForm: isForm,
      onConfirm: () {},
      child: const Text('polje'),
    );

    await pump(dialog(isForm: true));
    expect(find.text('Odustani'), findsNothing);
    expect(find.byTooltip('Zatvori'), findsOneWidget);

    await pump(dialog());
    expect(find.text('Odustani'), findsOneWidget);
  });
}
