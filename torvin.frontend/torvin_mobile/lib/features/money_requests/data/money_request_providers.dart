import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'money_request_response.dart';
import 'money_requests_repository.dart';

final moneyRequestsRepositoryProvider = Provider<MoneyRequestsRepository>(
  (ref) => MoneyRequestsRepository(ref.watch(apiClientProvider)),
);

/// Filteri liste: smjer (uvijek izabran, jer su Primljeni i Poslani tabovi) i status (`null` je svi). Record ima
/// jednakost po vrijednosti, pa isti filter daje istu listu.
typedef MoneyRequestFilter = ({TransactionDirection direction, MoneyRequestStatus? status});

/// Moji zahtjevi za novac u jednom smjeru, najnoviji prvi.
class MoneyRequestList extends PagedNotifier<MoneyRequestResponse> {
  MoneyRequestList(this.filter);

  final MoneyRequestFilter filter;

  @override
  Future<PagedResult<MoneyRequestResponse>> fetchPage(int page) =>
      ref.read(moneyRequestsRepositoryProvider).getPage(page: page, direction: filter.direction, status: filter.status);
}

final moneyRequestListProvider = AsyncNotifierProvider.autoDispose
    .family<MoneyRequestList, PagedList<MoneyRequestResponse>, MoneyRequestFilter>(
      MoneyRequestList.new,
      retry: noRetry,
    );

final moneyRequestProvider = FutureProvider.autoDispose.family<MoneyRequestResponse, int>(
  (ref, id) => ref.read(moneyRequestsRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Broj primljenih zahtjeva na čekanju, za pločicu "Zahtjevi za novac" u Uslugama (1b: "2 na čekanju").
final pendingReceivedCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(moneyRequestsRepositoryProvider).pendingReceivedCount(),
  retry: noRetry,
);

/// Raste sa svakim poslanim zahtjevom, pa lista ispod forme zna da treba pokazati poslane.
class SentMoneyRequests extends Notifier<int> {
  @override
  int build() => 0;

  void sent() => state++;
}

final sentMoneyRequestsProvider = NotifierProvider<SentMoneyRequests, int>(SentMoneyRequests.new);

/// Poslije svake promjene zahtjeva: liste (svi filteri), detalji i broj na čekanju.
void refreshMoneyRequests(WidgetRef ref) {
  ref.invalidate(moneyRequestListProvider);
  ref.invalidate(moneyRequestProvider);
  ref.invalidate(pendingReceivedCountProvider);
}
