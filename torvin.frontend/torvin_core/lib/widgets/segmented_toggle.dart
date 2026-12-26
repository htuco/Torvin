import 'package:material_ui/material_ui.dart';

import '../theme/app_constants.dart';
import '../theme/torvin_colors.dart';

/// Izbor jedne od nekoliko vrijednosti (prekidač perioda, 2a): okvir s ivicom, izabran segment taman s 600, ostali
/// sekundarni s 500. Klik na izabran segment ne radi ništa.
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final List<T> values;
  final String Function(T value) label;
  final T selected;

  /// `null` zaključa izbor (npr. dok se forma šalje).
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // U tamnoj temi je izabran segment tih (v3), a u svijetloj pun taman
    final dark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(AppConstants.rangeToggleInset),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border.all(color: scheme.outline),
        borderRadius: BorderRadius.circular(AppConstants.headerActionRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, value) in values.indexed) ...[
            if (index > 0) const SizedBox(width: AppConstants.rangeToggleGap),
            Material(
              color: value == selected ? (dark ? scheme.surfaceContainerHigh : scheme.inverseSurface) : Colors.transparent,
              borderRadius: BorderRadius.circular(AppConstants.rangeSegmentRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppConstants.rangeSegmentRadius),
                onTap: value == selected || onSelected == null ? null : () => onSelected!(value),
                child: Container(
                  height: AppConstants.rangeSegmentHeight,
                  padding: const EdgeInsets.symmetric(horizontal: AppConstants.rangeSegmentPadding),
                  alignment: Alignment.center,
                  child: Text(
                    label(value),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: value == selected ? FontWeight.w600 : FontWeight.w500,
                      color: value == selected
                          ? (dark ? scheme.onSurface : scheme.onInverseSurface)
                          : (dark ? scheme.onSurfaceVariant : context.torvinColors.neutralChip),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
