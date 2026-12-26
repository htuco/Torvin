import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_constants.dart';

/// Red ispod polja forme: greška s ikonom, a bez greške objašnjenje formata (ako postoji).
class FieldNote extends StatelessWidget {
  const FieldNote({super.key, this.error, this.helper});

  final String? error;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.labelMedium;
    final error = this.error;
    final helper = this.helper;

    if (error == null && helper == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingSM),
      child: error != null
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.circleAlert, size: AppConstants.fieldNoteIconSize, color: scheme.error),
                const SizedBox(width: AppConstants.spacingXS),
                Expanded(child: Text(error, style: style?.copyWith(color: scheme.error))),
              ],
            )
          : Text(helper!, style: style?.copyWith(color: scheme.onSurfaceVariant)),
    );
  }

  /// Labela polja: 13/16, srednja debljina, sekundarna boja (DS v2). Tema može dati drugu boju (`FieldLabelTheme`).
  static TextStyle? labelStyle(ThemeData theme) => theme.textTheme.bodySmall?.copyWith(
        height: 16 / 13,
        fontWeight: FontWeight.w500,
        color: theme.extension<FieldLabelTheme>()?.color ?? theme.colorScheme.onSurfaceVariant,
      );

  /// Podnaslov u redu ili pločici ("Dostupno …" u biraču kartice, podnaslov primaoca i Usluga): 12/16, 400,
  /// sekundarna boja.
  static TextStyle? captionStyle(ThemeData theme) => theme.textTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w400,
        color: theme.colorScheme.onSurfaceVariant,
      );
}

/// Boja labele polja u dijelu aplikacije čiji dizajn je drugačiji od ostatka (ekrani prijave na mobilnoj).
class FieldLabelTheme extends ThemeExtension<FieldLabelTheme> {
  const FieldLabelTheme(this.color);

  final Color color;

  @override
  FieldLabelTheme copyWith({Color? color}) => FieldLabelTheme(color ?? this.color);

  @override
  FieldLabelTheme lerp(FieldLabelTheme? other, double t) =>
      other == null ? this : FieldLabelTheme(Color.lerp(color, other.color, t)!);
}
