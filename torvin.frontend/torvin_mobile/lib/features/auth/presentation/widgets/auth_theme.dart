import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Mjere i boje auth ekrana (`dizajn-auth`), koje ostatak aplikacije nema.
abstract final class AuthStyle {
  static const double controlHeight = 52;
  static const double linkRowHeight = 44;
  static const double sheetOverlap = 16;
  static const double sheetRadius = 16;
  static const double loginHeroHeight = 268;
  static const double iconHeroHeight = 240;
  static const double titleSize = 28;
  static const double titleLineHeight = 36;
  static const double loginTitleSize = 30;
  static const double loginTitleLineHeight = 38;
  static const double buttonShadow = 8;

  static const Color heroBackground = Color(0xFF0B0B0C);
  static const Color heroText = Color(0xFFFDFDFD);
  static const Color heroSlogan = Color(0xFFB5B5B5);
  static const Color errorBorder = Color(0xFFFFC9C9);
  static const Color primaryShadow = Color(0x66E7000B);
  static const Color primaryPressed = Color(0xFFA30008);
}

/// Auth je uvijek svijetao, jer tamna varijanta nije dizajnirana. Boje su iste kao u aplikaciji, a razlikuju se
/// visina kontrola (52), tekst dugmeta (16), boja labele polja i tekst bez dodatnog razmaka među slovima.
ThemeData authTheme() {
  final base = AppTheme.theme(AppTheme.lightScheme(), TorvinColors.light, AuthStyle.controlHeight);
  // Materialova geometrija dodaje razmak među slovima stilovima koji ga sami ne zadaju
  TextStyle tight(TextStyle style) => style.copyWith(letterSpacing: 0);
  final text = base.textTheme;
  final textTheme = text.copyWith(
    headlineSmall: tight(text.headlineSmall!),
    bodyLarge: tight(text.bodyLarge!),
    bodyMedium: tight(text.bodyMedium!),
    bodySmall: tight(text.bodySmall!),
    labelMedium: tight(text.labelMedium!),
  );
  final buttonText = WidgetStatePropertyAll(
    textTheme.bodyLarge!.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
  );
  final filled = base.filledButtonTheme.style!;

  return base.copyWith(
    scaffoldBackgroundColor: base.colorScheme.surfaceContainerLowest,
    textTheme: textTheme,
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      hintStyle: textTheme.bodyLarge?.copyWith(color: base.colorScheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: filled.copyWith(
        textStyle: buttonText,
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed)
              ? AuthStyle.primaryPressed
              : filled.backgroundColor?.resolve(states),
        ),
        shadowColor: const WidgetStatePropertyAll(AuthStyle.primaryShadow),
        elevation: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? 0 : AuthStyle.buttonShadow,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: base.textButtonTheme.style!.copyWith(textStyle: buttonText)),
    extensions: [TorvinColors.light, FieldLabelTheme(TorvinColors.light.neutralChip)],
  );
}
