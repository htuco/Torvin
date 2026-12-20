import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filter_chips.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../data/standing_order_providers.dart';
import '../data/standing_order_response.dart';
import 'standing_order_appearance.dart';
import 'standing_order_tile.dart';

/// Moji trajni nalozi s filterom statusa, kao lista zahtjeva za novac.
class StandingOrdersScreen extends ConsumerStatefulWidget {
  const StandingOrdersScreen({super.key});

  @override
  ConsumerState<StandingOrdersScreen> createState() => _StandingOrdersScreenState();
}

class _StandingOrdersScreenState extends ConsumerState<StandingOrdersScreen> {
  StandingOrderStatus? _status;

  void _newOrder() => context.push(AppRoutes.newStandingOrder);

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final orders = ref.watch(standingOrderListProvider(status));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trajni nalozi'),
        actions: [
          IconButton(
            tooltip: 'Novi nalog',
            // Kvadrat 44 kao strelica lijevo (1g, 1p); razmak od ivice i veličinu ikone daje tema
            style: IconButton.styleFrom(
              fixedSize: const Size.square(AppConstants.subpageActionSize),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              // Bez providnog sloja pri pritisku, kao strelica lijevo (tema akcija zaglavlja ga inače vraća)
              overlayColor: Colors.transparent,
            ),
            icon: const Icon(LucideIcons.plus),
            onPressed: _newOrder,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppConstants.detailsTopPadding),
          FilterChips<StandingOrderStatus?>(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
            options: [('Svi statusi', null), for (final status in StandingOrderStatus.values) (status.label, status)],
            selected: status,
            onSelected: (value) => setState(() => _status = value),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          Expanded(
            child: orders.when(
              loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
              error: (error, _) => _state(
                ErrorState.screen(
                  title: 'Nalozi se nisu učitali',
                  message: ApiException.messageOf(error),
                  onRetry: () => ref.invalidate(standingOrderListProvider(status)),
                ),
              ),
              data: (page) => page.items.isEmpty ? _state(_empty()) : _list(page),
            ),
          ),
        ],
      ),
    );
  }

  /// Stanje preko ekrana stoji iznad dna sadržaja (16), kao historija (1r).
  static Widget _state(Widget state) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingMD),
    child: state,
  );

  Widget _empty() {
    final status = _status;
    if (status != null) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema rezultata',
        message: 'Nema naloga sa statusom „${status.label}”.',
        actionLabel: 'Ukloni filter',
        onAction: () => setState(() => _status = null),
        actionStyle: EmptyStateAction.outlined,
      );
    }

    return EmptyState.screen(
      icon: LucideIcons.repeat,
      title: 'Nema trajnih naloga',
      message: 'Zakažite plaćanje koje se ponavlja, npr. kiriju svakog mjeseca, a aplikacija ga izvršava sama.',
      actionLabel: 'Novi nalog',
      onAction: _newOrder,
      actionStyle: EmptyStateAction.compact,
    );
  }

  Widget _list(PagedList<StandingOrderResponse> page) {
    return LoadMoreListener(
      onLoadMore: () => ref.read(standingOrderListProvider(_status).notifier).loadMore(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppConstants.spacingLG, 0, AppConstants.spacingLG, AppConstants.spacingMD),
        children: [
          DetailsPanel.list(
            children: [
              for (final order in page.items)
                StandingOrderTile(
                  order: order,
                  onTap: () => context.push(AppRoutes.standingOrderDetails(order.id)),
                ),
            ],
          ),
          PagedListFooter(
            page: page,
            title: 'Stariji nalozi se nisu učitali',
            onRetry: () => ref.read(standingOrderListProvider(_status).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}
