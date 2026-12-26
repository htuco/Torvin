import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'administrator_response.dart';
import 'administrators_repository.dart';

final administratorsRepositoryProvider = Provider<AdministratorsRepository>(
  (ref) => AdministratorsRepository(ref.watch(apiClientProvider)),
);

/// Filteri tabele administratora i stranica.
class AdministratorFilter {
  const AdministratorFilter({this.isActive, this.fts = '', this.page = 1});

  /// `null` je "Svi statusi".
  final bool? isActive;
  final String fts;
  final int page;

  bool get isDefault => isActive == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class AdministratorFilterNotifier extends Notifier<AdministratorFilter> {
  @override
  AdministratorFilter build() => const AdministratorFilter();

  void setActive(bool? isActive) => state = AdministratorFilter(isActive: isActive, fts: state.fts);

  void setSearch(String fts) => state = AdministratorFilter(isActive: state.isActive, fts: fts);

  void goToPage(int page) => state = AdministratorFilter(isActive: state.isActive, fts: state.fts, page: page);

  void clear() => state = const AdministratorFilter();
}

final administratorFilterProvider = NotifierProvider.autoDispose<AdministratorFilterNotifier, AdministratorFilter>(
  AdministratorFilterNotifier.new,
);

/// Jedna stranica tabele za trenutni filter i sve izmjene administratora.
class AdministratorList extends AsyncNotifier<PagedResult<AdministratorResponse>> {
  AdministratorsRepository get _repository => ref.read(administratorsRepositoryProvider);

  @override
  Future<PagedResult<AdministratorResponse>> build() {
    final filter = ref.watch(administratorFilterProvider);
    return _repository.getPage(page: filter.page, isActive: filter.isActive, fts: filter.fts);
  }

  /// Novi administrator je prvi na prvoj stranici bez filtera, pa se lista vraća na nju.
  Future<AdministratorPasswordResponse> create(AdministratorDraft draft) async {
    final created = await _repository.create(draft);
    if (ref.mounted) {
      ref.read(administratorFilterProvider.notifier).clear();
      reload();
    }
    return created;
  }

  Future<AdministratorPasswordResponse> resetPassword(int id) async {
    final result = await _repository.resetPassword(id);
    reload();
    return result;
  }

  Future<void> deactivate(int id, String reason) async {
    await _repository.deactivate(id, reason: reason);
    reload();
  }

  Future<void> activate(int id) async {
    await _repository.activate(id);
    reload();
  }

  void reload() {
    if (ref.mounted) {
      ref.invalidateSelf();
      ref.invalidate(administratorCountProvider);
    }
  }
}

final administratorListProvider =
    AsyncNotifierProvider.autoDispose<AdministratorList, PagedResult<AdministratorResponse>>(
      AdministratorList.new,
      retry: noRetry,
    );

/// Broj svih administratora u zaglavlju, nezavisno od filtera.
final administratorCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(administratorsRepositoryProvider).count(),
  retry: noRetry,
);

/// Administrator čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
class SelectedAdministrator extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? id) => state = id;
}

final selectedAdministratorProvider = NotifierProvider.autoDispose<SelectedAdministrator, int?>(
  SelectedAdministrator.new,
);
