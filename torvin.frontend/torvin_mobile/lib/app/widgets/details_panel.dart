import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Bijeli panel s ivicom, sjenom kartice i razdjelnicima između redova. Boja je na `Material`, pa se vidi talas
/// dodira na redu. Redovi podataka (1g, 1l, 1p) imaju svjetliji razdjelnik od liste zapisa.
class DetailsPanel extends StatelessWidget {
  const DetailsPanel({super.key, required this.children}) : list = false;

  /// Lista zapisa (transakcije, omiljeni): razdjelnik liste iz 1b i 1o.
  const DetailsPanel.list({super.key, required this.children}) : list = true;

  final List<Widget> children;
  final bool list;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final divider = list ? context.torvinColors.listDivider : scheme.surfaceContainerHigh;
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppConstants.radiusCard)),
        boxShadow: [AppConstants.cardShadow],
      ),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
          side: BorderSide(color: scheme.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(color: divider),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Red podataka u dvije kolone: labela s ikonom lijevo i vrijednost desno. Tekst je `DetailsRow.text`, a može
/// biti i drugi widget (npr. `StatusChip`).
class DetailsRow extends StatelessWidget {
  const DetailsRow({super.key, required this.icon, required this.label, required this.value});

  DetailsRow.text({super.key, required this.icon, required this.label, required String text})
      : value = _ValueText(text);

  final IconData icon;
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
      child: Row(
        children: [
          Icon(icon, size: AppConstants.iconSize, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppConstants.spacingSM),
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(width: AppConstants.spacingMD),
          // Duga vrijednost (npr. napomena) se prelama desno, a labela ostaje u jednom redu
          Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
        ],
      ),
    );
  }
}

class _ValueText extends StatelessWidget {
  const _ValueText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(
        text,
        textAlign: TextAlign.end,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
      );
}
