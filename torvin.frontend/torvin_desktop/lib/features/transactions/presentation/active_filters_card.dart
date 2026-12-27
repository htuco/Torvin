import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../data/transaction_filter.dart';
import '../data/transaction_providers.dart';

/// "Aktivni filteri" (2h, 2i): kad lista nema šta pokazati, umjesto kartice filtera stoje čipovi primijenjenih filtera,
/// a X uklanja jedan po jedan.
class ActiveFiltersCard extends ConsumerWidget {
  const ActiveFiltersCard({super.key, required this.filter});

  final TransactionFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notifier = ref.read(transactionViewProvider.notifier);
    final status = ref
        .watch(transactionStatusesProvider)
        .value
        ?.where((item) => item.id == filter.statusId)
        .firstOrNull
        ?.name;
    final type = ref.watch(transactionTypesProvider).value?.where((item) => item.id == filter.typeId).firstOrNull?.name;

    final chips = [
      if (filter.period case final period?)
        ('${DateFormatter.date(period.start)} – ${DateFormatter.date(period.end)}', filter.withoutPeriod()),
      if (filter.statusId != null) ('Status: ${status ?? 'odabran'}', filter.withoutStatus()),
      if (filter.typeId != null) ('Tip: ${type ?? 'odabran'}', filter.withoutType()),
      if (filter.fts.isNotEmpty) ('Pretraga: ${filter.fts}', filter.withoutSearch()),
      if (filter.amountFromCents case final cents?)
        ('Iznos ≥ ${MoneyFormatter.centsText(cents)}', filter.withoutAmountFrom()),
      if (filter.amountToCents case final cents?)
        ('Iznos ≤ ${MoneyFormatter.centsText(cents)}', filter.withoutAmountTo()),
    ];

    return PanelCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingRow, horizontal: AppConstants.spacingMD),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: AppConstants.spacingSM,
                runSpacing: AppConstants.spacingSM,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppConstants.spacingXS),
                    child: Text(
                      'Aktivni filteri:',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  for (final (label, without) in chips)
                    _FilterChip(label: label, onRemove: () => notifier.apply(without)),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.spacingSM),
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, AppConstants.activeFilterChipHeight),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              onPressed: notifier.clear,
              child: const Text('Ukloni sve'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Čip 32 u tintu primarne s X (2h). Klik bilo gdje na čip uklanja filter.
class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppConstants.radiusFull);

    return Tooltip(
      message: 'Ukloni filter',
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onRemove,
          child: Container(
            height: AppConstants.activeFilterChipHeight,
            padding: AppConstants.activeFilterChipPadding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.chipGap),
                Icon(LucideIcons.x, size: AppConstants.filterChipIconSize, color: scheme.onPrimaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
