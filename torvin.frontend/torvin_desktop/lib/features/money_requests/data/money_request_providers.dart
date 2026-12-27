import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_money_request_response.dart';
import 'admin_money_requests_repository.dart';

final adminMoneyRequestsRepositoryProvider = Provider<AdminMoneyRequestsRepository>(
  (ref) => AdminMoneyRequestsRepository(ref.watch(apiClientProvider)),
);

/// Filteri tabele zahtjeva i stranica. Podrazumijevano su svi zahtjevi.
class MoneyRequestFilter {
  const MoneyRequestFilter({this.status, this.period, this.fts = '', this.page = 1});

  /// `null` je "Svi statusi".
  final MoneyRequestStatus? status;
  final DateTimeRange? period;
  final String fts;
  final int page;

  bool get isDefault => status == null && period == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class MoneyRequestFilterNotifier extends Notifier<MoneyRequestFilter> {
  @override
  MoneyRequestFilter build() => const MoneyRequestFilter();

  void setStatus(MoneyRequestStatus? status) =>
      state = MoneyRequestFilter(status: status, period: state.period, fts: state.fts);

  void setPeriod(DateTimeRange? period) =>
      state = MoneyRequestFilter(status: state.status, period: period, fts: state.fts);

  void setSearch(String fts) => state = MoneyRequestFilter(status: state.status, period: state.period, fts: fts);

  void goToPage(int page) =>
      state = MoneyRequestFilter(status: state.status, period: state.period, fts: state.fts, page: page);

  void clear() => state = const MoneyRequestFilter();
}

final moneyRequestFilterProvider = NotifierProvider.autoDispose<MoneyRequestFilterNotifier, MoneyRequestFilter>(
  MoneyRequestFilterNotifier.new,
);

/// Jedna stranica tabele za trenutni filter.
final moneyRequestListProvider = FutureProvider.autoDispose<PagedResult<AdminMoneyRequestResponse>>((ref) {
  final filter = ref.watch(moneyRequestFilterProvider);
  return ref
      .read(adminMoneyRequestsRepositoryProvider)
      .getPage(page: filter.page, status: filter.status, period: filter.period, fts: filter.fts);
}, retry: noRetry);

/// Broj svih zahtjeva u zaglavlju, nezavisno od filtera.
final moneyRequestCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminMoneyRequestsRepositoryProvider).count(),
  retry: noRetry,
);

/// Zahtjev čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
class SelectedMoneyRequest extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? id) => state = id;
}

final selectedMoneyRequestProvider = NotifierProvider.autoDispose<SelectedMoneyRequest, int?>(SelectedMoneyRequest.new);

final moneyRequestDetailProvider = FutureProvider.autoDispose.family<AdminMoneyRequestResponse, int>(
  (ref, id) => ref.read(adminMoneyRequestsRepositoryProvider).getById(id),
  retry: noRetry,
);
