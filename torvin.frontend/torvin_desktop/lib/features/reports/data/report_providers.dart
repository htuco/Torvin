import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/report_summary_response.dart';
import '../../cards/data/admin_cards_repository.dart';
import '../../cards/data/card_providers.dart';
import '../../transactions/data/admin_transactions_repository.dart';
import '../../transactions/data/transaction_filter.dart';
import '../../transactions/data/transaction_providers.dart';

/// Dva PDF izvještaja (prijava §4.1).
enum ReportKind {
  transactions('Transakcije', 'transakcije.pdf', 'Nema transakcija za izvještaj.', landscape: true),
  cards('Stanje kartica', 'stanje-kartica.pdf', 'Nema kartica za izvještaj.', landscape: false);

  const ReportKind(this.label, this.fallbackName, this.emptyMessage, {required this.landscape});

  final String label;

  /// Naziv fajla kad ga server ne pošalje.
  final String fallbackName;
  final String emptyMessage;

  /// Kako server okreće stranicu (`TransactionReportDocument`, `CardReportDocument`).
  final bool landscape;
}

/// Izabran izvještaj i njegovi parametri. Isti objekat ide u pregled i u PDF, pa PDF sadrži tačno prikazani skup.
class ReportFilter {
  const ReportFilter({this.kind = ReportKind.transactions, this.period, this.statusId, this.typeId});

  final ReportKind kind;

  /// Samo za transakcije: balans kartice nema historiju, pa je stanje uvijek današnje.
  final DateTimeRange? period;

  /// ID-evi iz šifarnika izabranog izvještaja; `null` su svi.
  final int? statusId;
  final int? typeId;

  bool get isDefault => period == null && statusId == null && typeId == null;
}

class ReportFilterNotifier extends Notifier<ReportFilter> {
  @override
  ReportFilter build() => const ReportFilter();

  /// Drugi izvještaj ima svoje statuse i tipove, pa počinje bez filtera.
  void show(ReportKind kind) => state = ReportFilter(kind: kind);

  void setPeriod(DateTimeRange? period) =>
      state = ReportFilter(kind: state.kind, period: period, statusId: state.statusId, typeId: state.typeId);

  void setStatus(int? statusId) =>
      state = ReportFilter(kind: state.kind, period: state.period, statusId: statusId, typeId: state.typeId);

  void setType(int? typeId) =>
      state = ReportFilter(kind: state.kind, period: state.period, statusId: state.statusId, typeId: typeId);

  void clear() => state = ReportFilter(kind: state.kind);
}

final reportFilterProvider = NotifierProvider.autoDispose<ReportFilterNotifier, ReportFilter>(ReportFilterNotifier.new);

/// Pregled i PDF izabranog izvještaja, kroz repozitorije transakcija i kartica.
class ReportsRepository {
  const ReportsRepository(this._transactions, this._cards);

  final AdminTransactionsRepository _transactions;
  final AdminCardsRepository _cards;

  Future<ReportSummaryResponse> getSummary(ReportFilter filter) => switch (filter.kind) {
    ReportKind.transactions => _transactions.getSummary(_transactionFilter(filter)),
    ReportKind.cards => _cards.getReportSummary(statusId: filter.statusId, typeId: filter.typeId),
  };

  Future<DownloadedFile> downloadPdf(ReportFilter filter) => switch (filter.kind) {
    ReportKind.transactions => _transactions.downloadPdf(_transactionFilter(filter)),
    ReportKind.cards => _cards.downloadReportPdf(statusId: filter.statusId, typeId: filter.typeId),
  };

  static TransactionFilter _transactionFilter(ReportFilter filter) =>
      TransactionFilter(period: filter.period, statusId: filter.statusId, typeId: filter.typeId);
}

final reportsRepositoryProvider = Provider<ReportsRepository>(
  (ref) => ReportsRepository(ref.watch(adminTransactionsRepositoryProvider), ref.watch(adminCardsRepositoryProvider)),
);

/// Zbirovi za izabrane parametre. Učitaju se na svaku promjenu.
final reportSummaryProvider = FutureProvider.autoDispose<ReportSummaryResponse>(
  (ref) => ref.read(reportsRepositoryProvider).getSummary(ref.watch(reportFilterProvider)),
  retry: noRetry,
);
