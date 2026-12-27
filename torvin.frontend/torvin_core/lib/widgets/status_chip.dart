import 'package:material_ui/material_ui.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';

/// Ton statusa. Koji status kartice, transakcije ili zahtjeva dobija koji ton odlučuje ekran tog featurea.
enum StatusTone { success, warning, error, neutral }

/// Boje tona: podloga chipa, tačka, riječ u chipu i riječ u redu liste. Neutralna tačka je `subdued` (DS), a riječ u
/// redu je tamniji ton statusa (`*Text`), jer nema podloge chipa (1o).
({Color tint, Color dot, Color chipText, Color labelText}) _toneColors(TorvinColors colors, StatusTone tone) =>
    switch (tone) {
      StatusTone.success => (
          tint: colors.successTint,
          dot: colors.successDot,
          chipText: colors.successChip,
          labelText: colors.successText,
        ),
      StatusTone.warning => (
          tint: colors.warningTint,
          dot: colors.warningDot,
          chipText: colors.warningChip,
          labelText: colors.warningText,
        ),
      StatusTone.error => (
          tint: colors.errorTint,
          dot: colors.errorDot,
          chipText: colors.errorChip,
          labelText: colors.errorText,
        ),
      StatusTone.neutral => (
          tint: colors.neutralTint,
          dot: colors.subdued,
          chipText: colors.neutralChip,
          labelText: colors.neutralChip,
        ),
    };

/// Status uvijek tačkom i riječju (DS v2): boja nikad nije jedini nosilac značenja.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.tone, this.compact = false, this.icon});

  /// Ikona umjesto tačke ("Email potvrđen" s kvačicom).
  final IconData? icon;

  final String label;
  final StatusTone tone;

  /// Manji chip iz tabela i panela admina (2a, 2d): 24 visine, padding 10, tekst 12.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = _toneColors(context.torvinColors, tone);

    return Container(
      height: compact ? AppConstants.chipHeightCompact : AppConstants.chipHeight,
      padding: EdgeInsets.symmetric(horizontal: compact ? AppConstants.chipPaddingCompact : AppConstants.spacingRow),
      decoration: BoxDecoration(color: colors.tint, borderRadius: BorderRadius.circular(AppConstants.radiusFull)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?)
            Icon(icon, size: AppConstants.fieldNoteIconSize, color: colors.chipText)
          else
            Container(
              width: AppConstants.statusDotSize,
              height: AppConstants.statusDotSize,
              decoration: BoxDecoration(color: colors.dot, shape: BoxShape.circle),
            ),
          const SizedBox(width: AppConstants.chipGap),
          Text(
            label,
            style: (compact ? Theme.of(context).textTheme.labelMedium : Theme.of(context).textTheme.bodySmall)
                ?.copyWith(color: colors.chipText, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

/// Status u redu liste (1o): tačka 7 i riječ 12/500, bez podloge, u istom redu s vremenom.
class StatusLabel extends StatelessWidget {
  const StatusLabel({
    super.key,
    required this.label,
    required this.tone,
    this.dotSize = AppConstants.statusLabelDotSize,
    this.gap = AppConstants.spacingXS,
  });

  final String label;
  final StatusTone tone;

  /// Tačka 7 i razmak 4 su mjere reda liste (1o). Kartica napretka na Početnoj (1b) crta tačku 8 i razmak 6.
  final double dotSize;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final colors = _toneColors(context.torvinColors, tone);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dotSize,
          height: dotSize,
          decoration: BoxDecoration(color: colors.dot, shape: BoxShape.circle),
        ),
        SizedBox(width: gap),
        // Uz veliki iznos na uskom telefonu red liste ostavi malo mjesta, pa se naziv statusa prelama
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.labelText)),
        ),
      ],
    );
  }
}
