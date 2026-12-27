import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'data_table_card.dart';

/// Stranice kratke liste u panelu: "1–5 od 23" i dvije strelice. Lista koja stane na jednu stranicu ih nema.
class PanelPager extends StatelessWidget {
  const PanelPager({super.key, required this.result, required this.onPage});

  /// Redova po stranici u panelu.
  static const int pageSize = 5;

  final PagedResult<Object> result;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final PagedResult(:page, :pageSize, :totalCount) = result;
    if (totalCount <= pageSize) {
      return const SizedBox.shrink();
    }

    final first = (page - 1) * pageSize + 1;
    final last = math.min(page * pageSize, totalCount);
    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingSM),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${CountFormatter.format(first)}–${CountFormatter.format(last)} od ${CountFormatter.format(totalCount)}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          PageButton(
            tooltip: 'Prethodni',
            onPressed: page > 1 ? () => onPage(page - 1) : null,
            child: const Icon(LucideIcons.chevronLeft, size: AppConstants.paginationIconSize),
          ),
          const SizedBox(width: AppConstants.spacingXS),
          PageButton(
            tooltip: 'Sljedeći',
            onPressed: last < totalCount ? () => onPage(page + 1) : null,
            child: const Icon(LucideIcons.chevronRight, size: AppConstants.paginationIconSize),
          ),
        ],
      ),
    );
  }
}
