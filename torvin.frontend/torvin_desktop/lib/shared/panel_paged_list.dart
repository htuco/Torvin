import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'panel_pager.dart';

/// Kratka lista u panelu sa svojim stranicama: učitavanje, prazno, greška i redovi.
class PanelPagedList<T extends Object> extends ConsumerStatefulWidget {
  const PanelPagedList({
    super.key,
    required this.title,
    required this.empty,
    required this.provider,
    required this.row,
    this.onRetry,
  });

  final String title;
  final String empty;
  final FutureProvider<PagedResult<T>> Function(int page) provider;
  final Widget Function(T item) row;

  /// Osvježi i ono od čega lista zavisi, prije nego što se stranica pročita ponovo.
  final VoidCallback? onRetry;

  @override
  ConsumerState<PanelPagedList<T>> createState() => _PanelPagedListState<T>();
}

class _PanelPagedListState<T extends Object> extends ConsumerState<PanelPagedList<T>> {
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = widget.provider(_page);

    return switch (ref.watch(provider)) {
      AsyncData(:final value) when value.totalCount == 0 => Text(
        widget.empty,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in value.items) widget.row(item),
          PanelPager(result: value, onPage: (page) => setState(() => _page = page)),
        ],
      ),
      AsyncError(:final error) => ErrorState(
        title: widget.title,
        message: ApiException.messageOf(error),
        onRetry: () {
          widget.onRetry?.call();
          ref.invalidate(provider);
        },
      ),
      _ => const Column(
        children: [
          SkeletonRow(),
          SizedBox(height: AppConstants.spacingRow),
          SkeletonRow(index: 1),
        ],
      ),
    };
  }
}
