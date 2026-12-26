import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_anomalies_repository.dart';
import 'anomaly_response.dart';

/// Filteri tabele anomalija i stranica. Podrazumijevano su transakcije koje čekaju pregled.
class AnomalyFilter {
  const AnomalyFilter({this.view = AnomalyView.waiting, this.period, this.fts = '', this.page = 1});

  final AnomalyView view;
  final DateTimeRange? period;
  final String fts;
  final int page;

  bool get isDefault => view == AnomalyView.waiting && period == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class AnomalyFilterNotifier extends Notifier<AnomalyFilter> {
  @override
  AnomalyFilter build() => const AnomalyFilter();

  void setView(AnomalyView view) =>
      state = AnomalyFilter(view: view, period: state.period, fts: state.fts);

  void setPeriod(DateTimeRange? period) =>
      state = AnomalyFilter(view: state.view, period: period, fts: state.fts);

  void setSearch(String fts) => state = AnomalyFilter(view: state.view, period: state.period, fts: fts);

  void goToPage(int page) =>
      state = AnomalyFilter(view: state.view, period: state.period, fts: state.fts, page: page);

  void clear() => state = const AnomalyFilter();
}

final anomalyFilterProvider = NotifierProvider.autoDispose<AnomalyFilterNotifier, AnomalyFilter>(
  AnomalyFilterNotifier.new,
);

/// Jedna stranica tabele za trenutni filter.
final anomalyListProvider = FutureProvider.autoDispose<PagedResult<AnomalyResponse>>((ref) {
  final filter = ref.watch(anomalyFilterProvider);
  return ref
      .read(adminAnomaliesRepositoryProvider)
      .getPage(page: filter.page, view: filter.view, period: filter.period, fts: filter.fts);
}, retry: noRetry);

/// Broj transakcija koje čekaju pregled, u zaglavlju, nezavisno od filtera.
final waitingAnomalyCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminAnomaliesRepositoryProvider).waitingCount(),
  retry: noRetry,
);

/// Red čiji su detalji otvoreni desno. Čuva se cijeli red, jer već nosi sve što panel prikazuje.
class SelectedAnomaly extends Notifier<AnomalyResponse?> {
  @override
  AnomalyResponse? build() => null;

  void select(AnomalyResponse? anomaly) => state = anomaly;
}

final selectedAnomalyProvider = NotifierProvider.autoDispose<SelectedAnomaly, AnomalyResponse?>(SelectedAnomaly.new);
