import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';

/// Napomena ispod vrijednosti KPI kartice i njen ton: rast je zelen, pad crven, a podatak bez ocjene sekundaran.
enum KpiNoteTone { positive, negative, neutral }

/// KPI kartica (v3 §5): siva ikona uz naziv, vrijednost 26 s jedinicom, napomena 12 ispod. Bez prometa u sistemu (2b)
/// kartica je siva, a napomena je "Još nema podataka".
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    this.unit,
    this.note,
    this.extra,
    this.noteTone = KpiNoteTone.neutral,
    this.empty = false,
  });

  final String label;
  final IconData icon;
  final String value;

  /// Jedinica iza vrijednosti (valuta prometa).
  final String? unit;
  final String? note;

  /// Neutralan red ispod napomene (promet u ostalim valutama), prelama se umjesto da se odsiječe.
  final String? extra;
  final KpiNoteTone noteTone;

  /// Sistem još nema prometa (2b).
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final secondary = scheme.onSurfaceVariant;
    final note = empty ? 'Još nema podataka' : this.note;
    final unit = this.unit;

    return PanelCard(
      child: Padding(
        padding: AppConstants.kpiCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: AppConstants.spacingSM,
              children: [
                Icon(icon, size: AppConstants.kpiLabelIconSize, color: secondary),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: secondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.kpiCardGap),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: value),
                    if (unit != null)
                      TextSpan(
                        text: ' $unit',
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: secondary),
                      ),
                  ],
                ),
                maxLines: 1,
                style: TextStyle(
                  fontSize: AppConstants.kpiValueSize,
                  height: AppConstants.kpiValueLineHeight / AppConstants.kpiValueSize,
                  fontWeight: FontWeight.w600,
                  color: empty ? secondary : scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: AppConstants.kpiCardGap),
            Text(
              note ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: switch (noteTone) {
                  _ when empty => secondary,
                  KpiNoteTone.positive => colors.successText,
                  KpiNoteTone.negative => colors.errorText,
                  KpiNoteTone.neutral => secondary,
                },
              ),
            ),
            if (extra case final extra?) Text(extra, style: theme.textTheme.labelMedium?.copyWith(color: secondary)),
          ],
        ),
      ),
    );
  }
}
