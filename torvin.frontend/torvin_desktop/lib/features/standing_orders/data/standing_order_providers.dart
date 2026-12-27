import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/panel_pager.dart';
import 'admin_standing_orders_repository.dart';

final adminStandingOrdersRepositoryProvider = Provider<AdminStandingOrdersRepository>(
  (ref) => AdminStandingOrdersRepository(ref.watch(apiClientProvider)),
);

/// Filteri tabele naloga i stranica. Podrazumijevano su svi nalozi.
class StandingOrderFilter {
  const StandingOrderFilter({this.status, this.frequency, this.fts = '', this.page = 1});

  /// `null` je "Svi statusi".
  final StandingOrderStatus? status;

  /// `null` je "Sve učestalosti".
  final StandingOrderFrequency? frequency;
  final String fts;
  final int page;

  bool get isDefault => status == null && frequency == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class StandingOrderFilterNotifier extends Notifier<StandingOrderFilter> {
  @override
  StandingOrderFilter build() => const StandingOrderFilter();

  void setStatus(StandingOrderStatus? status) =>
      state = StandingOrderFilter(status: status, frequency: state.frequency, fts: state.fts);

  void setFrequency(StandingOrderFrequency? frequency) =>
      state = StandingOrderFilter(status: state.status, frequency: frequency, fts: state.fts);

  void setSearch(String fts) => state = StandingOrderFilter(status: state.status, frequency: state.frequency, fts: fts);

  void goToPage(int page) =>
      state = StandingOrderFilter(status: state.status, frequency: state.frequency, fts: state.fts, page: page);

  void clear() => state = const StandingOrderFilter();
}

final standingOrderFilterProvider = NotifierProvider.autoDispose<StandingOrderFilterNotifier, StandingOrderFilter>(
  StandingOrderFilterNotifier.new,
);

/// Jedna stranica tabele za trenutni filter.
final standingOrderListProvider = FutureProvider.autoDispose<PagedResult<AdminStandingOrderResponse>>((ref) {
  final filter = ref.watch(standingOrderFilterProvider);
  return ref
      .read(adminStandingOrdersRepositoryProvider)
      .getPage(page: filter.page, status: filter.status, frequency: filter.frequency, fts: filter.fts);
}, retry: noRetry);

/// Broj svih naloga u zaglavlju, nezavisno od filtera.
final standingOrderCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminStandingOrdersRepositoryProvider).count(),
  retry: noRetry,
);

/// Nalog čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
class SelectedStandingOrder extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? id) => state = id;
}

final selectedStandingOrderProvider = NotifierProvider.autoDispose<SelectedStandingOrder, int?>(
  SelectedStandingOrder.new,
);

final standingOrderDetailProvider = FutureProvider.autoDispose.family<AdminStandingOrderResponse, int>(
  (ref, id) => ref.read(adminStandingOrdersRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Stranica pokušaja izvršenja u panelu naloga.
final standingOrderExecutionsProvider = FutureProvider.autoDispose
    .family<PagedResult<StandingOrderExecutionResponse>, ({int orderId, int page, StandingOrderExecutionStatus? status})>(
      (ref, key) => ref
          .read(adminStandingOrdersRepositoryProvider)
          .getExecutions(key.orderId, page: key.page, pageSize: PanelPager.pageSize, status: key.status),
      retry: noRetry,
    );
