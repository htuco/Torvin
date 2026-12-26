import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'standing_orders_repository.dart';

final standingOrdersRepositoryProvider = Provider<StandingOrdersRepository>(
  (ref) => StandingOrdersRepository(ref.watch(apiClientProvider)),
);

/// Moji trajni nalozi, najnoviji prvi. Argument je status iz filtera, a `null` znači sve.
class StandingOrderList extends PagedNotifier<StandingOrderResponse> {
  StandingOrderList(this.status);

  final StandingOrderStatus? status;

  @override
  Future<PagedResult<StandingOrderResponse>> fetchPage(int page) =>
      ref.read(standingOrdersRepositoryProvider).getPage(page: page, status: status);
}

final standingOrderListProvider = AsyncNotifierProvider.autoDispose
    .family<StandingOrderList, PagedList<StandingOrderResponse>, StandingOrderStatus?>(
      StandingOrderList.new,
      retry: noRetry,
    );

final standingOrderProvider = FutureProvider.autoDispose.family<StandingOrderResponse, int>(
  (ref, id) => ref.read(standingOrdersRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Nalog i filter njegovih pokušaja; `status: null` daje sve.
typedef StandingOrderExecutionsKey = ({int orderId, StandingOrderExecutionStatus? status});

/// Historija pokušaja jednog naloga.
class StandingOrderExecutions extends PagedNotifier<StandingOrderExecutionResponse> {
  StandingOrderExecutions(this.key);

  final StandingOrderExecutionsKey key;

  @override
  Future<PagedResult<StandingOrderExecutionResponse>> fetchPage(int page) =>
      ref.read(standingOrdersRepositoryProvider).executions(key.orderId, page: page, status: key.status);
}

final standingOrderExecutionsProvider = AsyncNotifierProvider.autoDispose
    .family<StandingOrderExecutions, PagedList<StandingOrderExecutionResponse>, StandingOrderExecutionsKey>(
      StandingOrderExecutions.new,
      retry: noRetry,
    );

/// Broj aktivnih naloga, za pločicu "Trajni nalozi" u Uslugama (1b: "3 aktivna").
final activeStandingOrderCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(standingOrdersRepositoryProvider).activeCount(),
  retry: noRetry,
);

/// Poslije svake promjene naloga: liste (svi filteri), detalji, historija i broj aktivnih.
void refreshStandingOrders(WidgetRef ref) {
  ref.invalidate(standingOrderListProvider);
  ref.invalidate(standingOrderProvider);
  ref.invalidate(standingOrderExecutionsProvider);
  ref.invalidate(activeStandingOrderCountProvider);
}
