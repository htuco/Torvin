import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Bijeli panel s ivicom, sjenom kartice i uvučenim razdjelnicima između redova. Boja je na `Material`, pa se vidi
/// talas dodira na redu.
class DetailsPanel extends StatelessWidget {
  const DetailsPanel({super.key, required this.children, this.padding = _padding});

  /// Lista zapisa (transakcije, omiljeni).
  const DetailsPanel.list({super.key, required this.children, this.padding = _padding});

  static const EdgeInsets _padding = EdgeInsets.symmetric(vertical: AppConstants.panelInset);

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                // Razdjelnik je uvučen 16 s obje strane (v3 §1)
                if (i > 0)
                  Divider(
                    color: scheme.surfaceContainerHigh,
                    indent: AppConstants.spacingMD,
                    endIndent: AppConstants.spacingMD,
                  ),
                children[i],
              ],
            ],
          ),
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
          const SizedBox(width: AppConstants.spacingRow),
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: context.torvinColors.neutralChip)),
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
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      );
}
