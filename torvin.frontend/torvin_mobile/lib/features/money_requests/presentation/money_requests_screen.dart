import 'package:material_ui/material_ui.dart';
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
import '../data/money_request_providers.dart';
import '../data/money_request_response.dart';
import 'money_request_tile.dart';

/// Moji zahtjevi za novac: primljeni (traže novac od mene) i poslani, s filterom statusa. Primljeni su prvi, jer
/// čekaju moj odgovor.
class MoneyRequestsScreen extends ConsumerStatefulWidget {
  const MoneyRequestsScreen({super.key});

  @override
  ConsumerState<MoneyRequestsScreen> createState() => _MoneyRequestsScreenState();
}

class _MoneyRequestsScreenState extends ConsumerState<MoneyRequestsScreen> {
  MoneyRequestFilter _filter = (direction: TransactionDirection.received, status: null);

  void _newRequest() => context.push(AppRoutes.newMoneyRequest);

  void _setStatus(MoneyRequestStatus? status) =>
      setState(() => _filter = (direction: _filter.direction, status: status));

  Future<void> _chooseStatus() async {
    // Zapis oko vrijednosti razlikuje "Očisti" (svi statusi) od zatvaranja bez izbora
    final chosen = await showFilterSheet<({MoneyRequestStatus? status})>(
      context,
      title: 'Status',
      initial: (status: _filter.status),
      cleared: (status: null),
      builder: (_, value, change) => FilterPills<MoneyRequestStatus?>(
        options: [('Svi', null), for (final status in MoneyRequestStatus.values) (status.label, status)],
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
    final filter = _filter;
    final requests = ref.watch(moneyRequestListProvider(filter));
    // Lista ispod forme pređe na poslane tek kad je zahtjev poslan, da ga korisnik vidi na vrhu kad se vrati
    ref.listen(
      sentMoneyRequestsProvider,
      (_, _) => setState(() => _filter = (direction: TransactionDirection.sent, status: null)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Zahtjevi za novac'),
        actions: [
          HeaderAddButton(tooltip: 'Novi zahtjev', onPressed: _newRequest),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppConstants.detailsTopPadding),
          TorvinSegmented<TransactionDirection>(
            options: const [('Primljeni', TransactionDirection.received), ('Poslani', TransactionDirection.sent)],
            selected: filter.direction,
            onSelected: (direction) => setState(() => _filter = (direction: direction, status: filter.status)),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          TorvinFilterRow(
            children: [
              TorvinFilterButton(count: filter.status == null ? 0 : 1, onPressed: _chooseStatus),
              TorvinFilterChip(
                label: 'Status',
                value: filter.status?.label,
                icon: LucideIcons.circleDot,
                onPressed: _chooseStatus,
                onClear: () => _setStatus(null),
              ),
            ],
          ),
          if (filter.status != null && requests.value != null)
            TorvinFilterSummary(
              text: countText(requests.value!.totalCount, 'zahtjev', 'zahtjeva', 'zahtjeva'),
              onClear: () => _setStatus(null),
            ),
          const SizedBox(height: AppConstants.filterSheetGap),
          Expanded(
            child: requests.when(
              loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
              error: (error, _) => _state(
                ErrorState.screen(
                  title: 'Zahtjevi se nisu učitali',
                  message: ApiException.messageOf(error),
                  onRetry: () => ref.invalidate(moneyRequestListProvider(filter)),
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
    if (_filter.status != null) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema rezultata',
        message: 'Nema zahtjeva sa statusom „${_filter.status!.label}”.',
        actionLabel: 'Ukloni filter',
        onAction: () => setState(() => _filter = (direction: _filter.direction, status: null)),
        actionStyle: EmptyStateAction.outlined,
      );
    }

    final received = _filter.direction == TransactionDirection.received;
    return EmptyState.screen(
      icon: LucideIcons.handCoins,
      title: received ? 'Nema primljenih zahtjeva' : 'Nema poslanih zahtjeva',
      message: received
          ? 'Kada neko zatraži novac od vas, zahtjev će se pojaviti ovdje.'
          : 'Zatražite novac od drugog korisnika, a on ga plaća sa svoje kartice.',
      actionLabel: 'Novi zahtjev',
      onAction: _newRequest,
      actionStyle: EmptyStateAction.compact,
    );
  }

  Widget _list(PagedList<MoneyRequestResponse> page) {
    return LoadMoreListener(
      onLoadMore: () => ref.read(moneyRequestListProvider(_filter).notifier).loadMore(),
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
              for (final request in page.items)
                MoneyRequestTile(
                  request: request,
                  onTap: () => context.push(AppRoutes.moneyRequestDetails(request.id)),
                ),
            ],
          ),
          PagedListFooter(
            page: page,
            title: 'Stariji zahtjevi se nisu učitali',
            onRetry: () => ref.read(moneyRequestListProvider(_filter).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}
