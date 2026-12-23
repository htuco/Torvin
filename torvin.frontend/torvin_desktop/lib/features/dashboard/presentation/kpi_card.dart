import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';

/// Napomena ispod vrijednosti KPI kartice i njen ton: rast je zelen, pad crven, a podatak bez ocjene sekundaran.
enum KpiNoteTone { positive, negative, neutral }

/// KPI kartica (2a): naziv i ikona u kućici gore, vrijednost 26/34 s jedinicom, napomena 12/16 ispod. Bez prometa u
/// sistemu (2b) kartica je siva, a napomena je "Još nema podataka".
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    this.unit,
    this.note,
    this.noteTone = KpiNoteTone.neutral,
    this.empty = false,
  });

  final String label;
  final IconData icon;
  final String value;

  /// Jedinica iza vrijednosti (valuta prometa).
  final String? unit;
  final String? note;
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
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: secondary,
                      height: AppConstants.detailsSectionTitleLineHeight / theme.textTheme.bodySmall!.fontSize!,
                    ),
                  ),
                ),
                Container(
                  width: AppConstants.kpiIconBox,
                  height: AppConstants.kpiIconBox,
                  decoration: BoxDecoration(
                    color: empty ? scheme.surfaceContainerHigh : scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
                  ),
                  child: Icon(icon, size: AppConstants.kpiIconSize, color: empty ? secondary : scheme.error),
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
                ),
              ),
            ),
            const SizedBox(height: AppConstants.kpiCardGap),
            Text(
              note ?? '',
              maxLines: 1,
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
          ],
        ),
      ),
    );
  }
}
