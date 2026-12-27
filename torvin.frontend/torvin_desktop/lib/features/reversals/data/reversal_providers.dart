import 'dart:async';

import 'package:material_ui/material_ui.dart' show AppLifecycleListener, DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_reversals_repository.dart';
import 'reversal_detail_response.dart';

final adminReversalsRepositoryProvider = Provider<AdminReversalsRepository>(
  (ref) => AdminReversalsRepository(ref.watch(apiClientProvider)),
);

/// Filteri tabele poništenja i stranica. Podrazumijevano su zahtjevi na čekanju, jer se ekran otvara da bi se
/// odlučilo, a badge u meniju broji baš njih.
class ReversalFilter {
  const ReversalFilter({this.status = ReversalRequestStatus.pending, this.period, this.fts = '', this.page = 1});

  /// `null` je "Svi statusi".
  final ReversalRequestStatus? status;
  final DateTimeRange? period;
  final String fts;
  final int page;

  /// Samo "Na čekanju", bez pretrage i perioda: prazna lista tada znači da nema posla, a ne da filter ništa ne nalazi.
  bool get isDefault => status == ReversalRequestStatus.pending && period == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class ReversalFilterNotifier extends Notifier<ReversalFilter> {
  @override
  ReversalFilter build() => const ReversalFilter();

  void setStatus(ReversalRequestStatus? status) =>
      state = ReversalFilter(status: status, period: state.period, fts: state.fts);

  void setPeriod(DateTimeRange? period) => state = ReversalFilter(status: state.status, period: period, fts: state.fts);

  void setSearch(String fts) => state = ReversalFilter(status: state.status, period: state.period, fts: fts);

  void goToPage(int page) =>
      state = ReversalFilter(status: state.status, period: state.period, fts: state.fts, page: page);

  /// "Ukloni filtere": svi statusi, bez perioda i pretrage.
  void clear() => state = const ReversalFilter(status: null);
}

final reversalFilterProvider = NotifierProvider.autoDispose<ReversalFilterNotifier, ReversalFilter>(
  ReversalFilterNotifier.new,
);

/// Jedna stranica tabele za trenutni filter.
class ReversalList extends AsyncNotifier<PagedResult<ReversalRequestResponse>> {
  @override
  Future<PagedResult<ReversalRequestResponse>> build() {
    final filter = ref.watch(reversalFilterProvider);
    return ref
        .read(adminReversalsRepositoryProvider)
        .getPage(page: filter.page, status: filter.status, period: filter.period, fts: filter.fts);
  }

  /// Zamijeni red odlučenim zahtjevom, da se status promijeni na mjestu. Red ostaje i kad više ne odgovara filteru
  /// "Na čekanju", a nestaje pri sljedećem učitavanju.
  void replace(ReversalRequestResponse request) {
    final page = state.value;
    if (page == null) {
      return;
    }
    state = AsyncData(
      PagedResult(
        items: [for (final item in page.items) item.id == request.id ? request : item],
        totalCount: page.totalCount,
        page: page.page,
        pageSize: page.pageSize,
      ),
    );
  }
}

final reversalListProvider = AsyncNotifierProvider.autoDispose<ReversalList, PagedResult<ReversalRequestResponse>>(
  ReversalList.new,
  retry: noRetry,
);

/// Zahtjev čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
class SelectedReversal extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? id) => state = id;
}

final selectedReversalProvider = NotifierProvider.autoDispose<SelectedReversal, int?>(SelectedReversal.new);

/// Detalji jednog zahtjeva i odluka o njemu. Server vraća osvježen detalj, pa se panel, red tabele i badge
/// mijenjaju bez ponovnog učitavanja liste.
class ReversalDetail extends AsyncNotifier<ReversalRequestDetailResponse> {
  ReversalDetail(this.id);

  final int id;

  @override
  Future<ReversalRequestDetailResponse> build() => ref.read(adminReversalsRepositoryProvider).getById(id);

  Future<void> approve() async => _decided(await ref.read(adminReversalsRepositoryProvider).approve(id));

  Future<void> reject(String reason) async =>
      _decided(await ref.read(adminReversalsRepositoryProvider).reject(id, reason: reason));

  /// Ponovo učita detalj i stranicu tabele, npr. kad je drugi administrator već odlučio.
  void reload() {
    ref.invalidateSelf();
    ref.invalidate(reversalListProvider);
  }

  void _decided(ReversalRequestDetailResponse detail) {
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(detail);
    ref.read(reversalListProvider.notifier).replace(detail.request);
    ref.read(pendingReversalsPollerProvider.notifier).refresh();
  }
}

final reversalDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ReversalDetail, ReversalRequestDetailResponse, int>(ReversalDetail.new, retry: noRetry);

/// Broj zahtjeva na čekanju za badge u meniju, osvježen pollingom svakih 30 s dok je aplikacija na ekranu (kao broj
/// nepročitanih notifikacija na mobilnoj). Kad je prozor skriven polling staje, a kad se vrati broj se odmah
/// osvježi. Bez prijave ne radi ništa i broj je 0, a s prijavom je `null` dok se prvi put ne pročita, pa ekran
/// razlikuje prvo čitanje od novog zahtjeva.
class PendingReversalsPoller extends Notifier<int?> {
  static const Duration interval = Duration(seconds: 30);

  Timer? _timer;

  @override
  int? build() {
    // Nova prijava (ili odjava) pravi poller iznova, pa broj prethodne sesije ne ostaje
    final session = ref.watch(authControllerProvider).value;
    if (session == null) {
      return 0;
    }

    final lifecycle = AppLifecycleListener(onShow: _start, onHide: _stop);
    ref.onDispose(() {
      _stop();
      lifecycle.dispose();
    });

    _start();
    return null;
  }

  /// Odmah pročita broj i nastavi na svakih 30 s.
  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => refresh());
    refresh();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Greška ostavlja zadnji poznati broj, a sljedeći krug pokuša ponovo. Istekla prijava (401) sama odjavljuje.
  Future<void> refresh() async {
    try {
      final count = await ref.read(adminReversalsRepositoryProvider).pendingCount();
      if (ref.mounted) {
        state = count;
      }
    } on ApiException {
      return;
    }
  }
}

final pendingReversalsPollerProvider = NotifierProvider.autoDispose<PendingReversalsPoller, int?>(
  PendingReversalsPoller.new,
);
