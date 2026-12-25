import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filters.dart';
import '../../../app/widgets/header_add_button.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../data/standing_order_providers.dart';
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

  void _setStatus(StandingOrderStatus? status) => setState(() => _status = status);

  Future<void> _chooseStatus() async {
    // Zapis oko vrijednosti razlikuje "Očisti" (svi statusi) od zatvaranja bez izbora
    final chosen = await showFilterSheet<({StandingOrderStatus? status})>(
      context,
      title: 'Status',
      initial: (status: _status),
      cleared: (status: null),
      builder: (_, value, change) => FilterPills<StandingOrderStatus?>(
        options: [('Svi', null), for (final status in StandingOrderStatus.values) (status.label, status)],
        selected: value.status,
        onSelected: (status) => change((status: status)),
      ),
    );
    if (chosen != null && mounted) {
      _setStatus(chosen.status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final orders = ref.watch(standingOrderListProvider(status));

    return Scaffold(
      appBar: AppBar(
        // Sjena crvenog "+" izlazi ispod zaglavlja
        clipBehavior: Clip.none,
        title: const Text('Trajni nalozi'),
        actions: [
          HeaderAddButton(tooltip: 'Novi nalog', onPressed: _newOrder),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppConstants.detailsTopPadding),
          TorvinSegmented<StandingOrderStatus?>(
            options: const [
              ('Svi', null),
              ('Aktivni', StandingOrderStatus.active),
              ('Pauzirani', StandingOrderStatus.paused),
            ],
            selected: status,
            onSelected: _setStatus,
          ),
          const SizedBox(height: AppConstants.spacingMD),
          // Čip nudi i statuse kojih nema u segmentima (otkazan, završen, neuspio)
          TorvinFilterRow(
            children: [
              TorvinFilterButton(count: status == null ? 0 : 1, onPressed: _chooseStatus),
              TorvinFilterChip(
                label: 'Status',
                value: status?.label,
                icon: LucideIcons.circleDot,
                onPressed: _chooseStatus,
                onClear: () => _setStatus(null),
              ),
            ],
          ),
          if (status != null && orders.value != null)
            TorvinFilterSummary(
              text: countText(orders.value!.totalCount, 'nalog', 'naloga', 'naloga'),
              onClear: () => _setStatus(null),
            ),
          const SizedBox(height: AppConstants.filterSheetGap),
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
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          0,
          AppConstants.spacingLG,
          AppConstants.spacingMD,
        ).withBottomInset(context),
        children: [
          DetailsPanel.list(
            children: [
              for (final order in page.items)
                StandingOrderTile(order: order, onTap: () => context.push(AppRoutes.standingOrderDetails(order.id))),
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
