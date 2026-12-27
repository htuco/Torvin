import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

/// Kontrast po WCAG 2.1: (svjetlija + 0,05) / (tamnija + 0,05).
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('svijetla i tamna tema imaju odgovarajuću svjetlinu i primarnu iz dizajna v2', () {
    expect(AppTheme.lightTheme.brightness, Brightness.light);
    expect(AppTheme.darkTheme.brightness, Brightness.dark);
    expect(AppTheme.lightTheme.colorScheme.primary, const Color(0xFFE7000B));
    expect(AppTheme.darkTheme.colorScheme.primary, const Color(0xFFFB2C36));
  });

  test('font je Inter iz paketa, bez preuzimanja s interneta', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      expect(theme.textTheme.bodyMedium!.fontFamily, contains('Inter'));
    }
  });

  test('i teme komponenata koriste Inter, a ne font uređaja', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme, AppTheme.desktopLightTheme, AppTheme.desktopDarkTheme]) {
      final styles = {
        'zaglavlje': theme.appBarTheme.titleTextStyle,
        'primarno dugme': theme.filledButtonTheme.style!.textStyle!.resolve({}),
        'sporedno dugme': theme.outlinedButtonTheme.style!.textStyle!.resolve({}),
        'tekst dugme': theme.textButtonTheme.style!.textStyle!.resolve({}),
        'čip': theme.chipTheme.labelStyle,
        'izabran čip': theme.chipTheme.secondaryLabelStyle,
        'snackbar': theme.snackBarTheme.contentTextStyle,
        'tooltip': theme.tooltipTheme.textStyle,
        'hint': theme.inputDecorationTheme.hintStyle,
      };
      for (final MapEntry(:key, :value) in styles.entries) {
        expect(value!.fontFamily, AppTheme.fontFamily, reason: key);
      }
    }
  });

  testWidgets('tekst filter čipa se vidi: tamni na neizabranom, a svijetli na izabranom', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Row(children: [
            ChoiceChip(label: const Text('Sve'), selected: true, onSelected: (_) {}),
            ChoiceChip(label: const Text('Poslano'), selected: false, onSelected: (_) {}),
          ]),
        ),
      ));
      await tester.pumpAndSettle();

      TextStyle styleOf(String label) =>
          tester.widget<RichText>(find.descendant(of: find.text(label), matching: find.byType(RichText))).text.style!;

      expect(styleOf('Sve').color, theme.colorScheme.onInverseSurface);
      expect(styleOf('Poslano').color, theme.colorScheme.onSurface);
      expect(styleOf('Poslano').fontFamily, AppTheme.fontFamily);
    }
  });

  test('dugme visine 48 (mobilna) ima tekst 15/600, a dugme visine 40 (desktop) 14/600', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final style = theme.filledButtonTheme.style!.textStyle!.resolve({})!;
      expect((style.fontSize, style.fontWeight), (15, FontWeight.w600));
      expect(theme.outlinedButtonTheme.style!.textStyle!.resolve({})!.fontSize, 15);
    }
    for (final theme in [AppTheme.desktopLightTheme, AppTheme.desktopDarkTheme]) {
      final style = theme.filledButtonTheme.style!.textStyle!.resolve({})!;
      expect((style.fontSize, style.fontWeight), (14, FontWeight.w600));
    }
  });

  test('razmak slova je 0 u svim stilovima osim naslova grupe u sidebaru', () {
    final text = AppTheme.lightTheme.textTheme;
    for (final style in [
      text.displayLarge, text.displayMedium, text.displaySmall, text.headlineLarge, text.headlineMedium,
      text.headlineSmall, text.titleLarge, text.titleMedium, text.titleSmall, text.bodyLarge, text.bodyMedium,
      text.bodySmall, text.labelLarge, text.labelMedium,
    ]) {
      expect(style!.letterSpacing, 0);
    }
    expect(text.labelSmall!.letterSpacing, 0.88);
  });

  test('obje teme registruju TorvinColors', () {
    expect(AppTheme.lightTheme.extension<TorvinColors>(), TorvinColors.light);
    expect(AppTheme.darkTheme.extension<TorvinColors>(), TorvinColors.dark);
  });

  test('zaglavlje podekrana mobilne: naslov 18/600 u sredini i dugme nazad 24 od ivice; desktop ostaje Material', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final appBar = theme.appBarTheme;
      expect(appBar.centerTitle, isTrue);
      expect(appBar.leadingWidth, AppConstants.subpageLeadingWidth);
      expect((appBar.titleTextStyle!.fontSize, appBar.titleTextStyle!.fontWeight), (18, FontWeight.w600));
      expect(theme.actionIconTheme?.backButtonIconBuilder, isNotNull);
    }
    for (final theme in [AppTheme.desktopLightTheme, AppTheme.desktopDarkTheme]) {
      expect(theme.appBarTheme.centerTitle, isFalse);
      expect(theme.appBarTheme.leadingWidth, isNull);
      expect(theme.appBarTheme.titleTextStyle!.fontSize, 18);
      expect(theme.actionIconTheme, isNull);
    }
  });

  test('onemogućeno dugme je muted s ivicom (DS), u obje aplikacije i obje teme', () {
    const disabled = {WidgetState.disabled};
    for (final theme in [
      AppTheme.lightTheme,
      AppTheme.darkTheme,
      AppTheme.desktopLightTheme,
      AppTheme.desktopDarkTheme,
    ]) {
      final scheme = theme.colorScheme;
      for (final style in [theme.filledButtonTheme.style!, theme.outlinedButtonTheme.style!]) {
        expect(style.backgroundColor!.resolve(disabled), scheme.surfaceContainerHigh);
        expect(style.side!.resolve(disabled), BorderSide(color: scheme.outline));
      }
      // Dostupno glavno dugme i dalje nema ivicu
      expect(theme.filledButtonTheme.style!.side!.resolve({}), BorderSide.none);
    }
  });

  testWidgets('dugme Nazad na mobilnoj je kvadrat 44 s ivicom i chevronom 22 (dizajn v3 §1)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SizedBox()),
    ));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => Scaffold(appBar: AppBar(title: const Text('Detalji')))));
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(find.descendant(of: find.byType(BackButton), matching: find.byType(Icon)));
    expect((icon.icon, icon.size), (LucideIcons.chevronLeft, 22));
    final box = find.descendant(of: find.byType(BackButton), matching: find.byType(DecoratedBox)).last;
    expect(tester.getSize(box), const Size.square(AppConstants.subpageActionSize));
    final decoration = tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
    expect(decoration.border, Border.all(color: AppTheme.lightTheme.colorScheme.outline));
    expect(tester.takeException(), isNull);
    // Kvadrat 44 je 24 od lijeve ivice, kao sadržaj
    expect(tester.getCenter(find.byType(BackButton)).dx, 24 + 44 / 2);
  });

  testWidgets(
    'dugme je 48 (mobilna) i 40 (desktop) i na Windowsu i macOS-u, ne 8 niže',
    (tester) async {
      // Bez gustine u temi Flutter na desktop platformama uzima kompaktnu, koja smanji svako dugme za 8
      for (final (theme, height) in [
        (AppTheme.lightTheme, AppConstants.buttonHeight),
        (AppTheme.desktopDarkTheme, AppConstants.buttonHeightDesktop),
      ]) {
        expect(theme.visualDensity, VisualDensity.standard);
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
          home: Scaffold(
            body: Center(child: FilledButton(onPressed: () {}, child: const Text('Nastavi'))),
          ),
        ));
        expect(tester.getSize(find.byType(FilledButton)).height, height);
      }
    },
    variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS}),
  );

  test('desktop tema ima niža dugmad od mobilne', () {
    double height(ThemeData theme) => theme.filledButtonTheme.style!.minimumSize!.resolve({})!.height;

    expect(height(AppTheme.lightTheme), AppConstants.buttonHeight);
    expect(height(AppTheme.desktopLightTheme), AppConstants.buttonHeightDesktop);
  });

  test('tekst ima kontrast najmanje 4,5:1 (WCAG AA) u obje teme', () {
    for (final (scheme, colors) in [
      (AppTheme.lightScheme(), TorvinColors.light),
      (AppTheme.darkScheme(), TorvinColors.dark),
    ]) {
      final card = scheme.surfaceContainerLowest;
      final pairs = <String, (Color, Color)>{
        'tekst na pozadini': (scheme.onSurface, scheme.surface),
        'sekundarni tekst na kartici': (scheme.onSurfaceVariant, card),
        'tekst na primarnoj': (scheme.onPrimary, scheme.primary),
        'tekst na grešci': (scheme.onError, scheme.error),
        'tint primarne': (scheme.onPrimaryContainer, scheme.primaryContainer),
        'uspjeh na kartici': (colors.successText, card),
        'upozorenje na kartici': (colors.warningText, card),
        'greška na kartici': (colors.errorText, card),
        'chip uspjeh': (colors.successChip, colors.successTint),
        'chip upozorenje': (colors.warningChip, colors.warningTint),
        'chip greška': (colors.errorChip, colors.errorTint),
        'chip neutralno': (colors.neutralChip, colors.neutralTint),
        'sidebar': (colors.sidebarText, colors.sidebar),
        'badge sidebara': (colors.badgeText, colors.warningDot),
      };

      for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries) {
        expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '${scheme.brightness.name}: $name');
      }
    }
  });
}
