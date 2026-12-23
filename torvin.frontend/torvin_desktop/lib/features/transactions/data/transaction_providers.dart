import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_transaction_response.dart';
import '../../anomalies/data/admin_anomalies_repository.dart';
import '../../anomalies/data/anomaly_response.dart';
import 'admin_transactions_repository.dart';
import 'transaction_filter.dart';
import 'transaction_report_summary_response.dart';

final adminTransactionsRepositoryProvider = Provider<AdminTransactionsRepository>(
  (ref) => AdminTransactionsRepository(ref.watch(apiClientProvider)),
);

/// Primijenjeni filter i stranica tabele. Filter je zaseban objekat, da nova stranica ne pokrene i novi zbir.
class TransactionView {
  const TransactionView({this.filter = const TransactionFilter(), this.page = 1});

  final TransactionFilter filter;
  final int page;
}

/// Novi filter vraća tabelu na prvu stranicu, jer stara stranica u njemu možda ne postoji.
class TransactionViewNotifier extends Notifier<TransactionView> {
  @override
  TransactionView build() => const TransactionView();

  void apply(TransactionFilter filter) => state = TransactionView(filter: filter);

  void goToPage(int page) => state = TransactionView(filter: state.filter, page: page);

  void clear() => state = const TransactionView();
}

final transactionViewProvider = NotifierProvider.autoDispose<TransactionViewNotifier, TransactionView>(
  TransactionViewNotifier.new,
);

/// Jedna stranica tabele za primijenjeni filter.
final transactionListProvider = FutureProvider.autoDispose<PagedResult<AdminTransactionResponse>>((ref) {
  final view = ref.watch(transactionViewProvider);
  return ref.read(adminTransactionsRepositoryProvider).getPage(view.filter, page: view.page);
}, retry: noRetry);

/// Broj i zbir za primijenjeni filter, isti koji idu u PDF.
final transactionSummaryProvider = FutureProvider.autoDispose<TransactionReportSummaryResponse>((ref) {
  final filter = ref.watch(transactionViewProvider.select((view) => view.filter));
  return ref.read(adminTransactionsRepositoryProvider).getSummary(filter);
}, retry: noRetry);

/// Broj svih transakcija u zaglavlju, nezavisno od filtera.
final transactionCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminTransactionsRepositoryProvider).count(),
  retry: noRetry,
);

/// Šifarnici za padajuće liste filtera.
final transactionTypesProvider = FutureProvider.autoDispose<List<TransactionTypeResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).transactionTypes(),
  retry: noRetry,
);

final transactionStatusesProvider = FutureProvider.autoDispose<List<TransactionStatusResponse>>(
  (ref) => ref.read(referenceRepositoryProvider).transactionStatuses(),
  retry: noRetry,
);

/// Transakcija čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
///
/// Nije `autoDispose`, jer ga drugi ekrani (npr. Anomalije) postave prije nego što se ovaj otvori. Traje jednu prijavu.
class SelectedTransaction extends Notifier<int?> {
  @override
  int? build() {
    ref.watch(authControllerProvider.select((auth) => auth.value?.token));
    return null;
  }

  void select(int? id) => state = id;
}

final selectedTransactionProvider = NotifierProvider<SelectedTransaction, int?>(SelectedTransaction.new);

final transactionDetailProvider = FutureProvider.autoDispose.family<AdminTransactionResponse, int>(
  (ref, id) => ref.read(adminTransactionsRepositoryProvider).getById(id),
  retry: noRetry,
);

/// Doprinosi signala označene transakcije. Čita se samo kad transakcija ima skor.
final transactionAnomalyProvider = FutureProvider.autoDispose
    .family<AnomalyResponse?, ({int transactionId, String referenceNumber})>(
      (ref, key) => ref
          .read(adminAnomaliesRepositoryProvider)
          .forTransaction(transactionId: key.transactionId, referenceNumber: key.referenceNumber),
      retry: noRetry,
    );
