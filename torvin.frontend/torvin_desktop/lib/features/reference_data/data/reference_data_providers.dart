import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'reference_data_repository.dart';
import 'reference_item.dart';
import 'reference_kind.dart';

final referenceDataRepositoryProvider = Provider<ReferenceDataRepository>(
  (ref) => ReferenceDataRepository(ref.watch(apiClientProvider)),
);

/// Izabran šifarnik, pretraga i stranica.
class ReferenceFilter {
  const ReferenceFilter({this.kind = ReferenceKind.cardTypes, this.fts = '', this.page = 1});

  final ReferenceKind kind;
  final String fts;
  final int page;
}

/// Drugi šifarnik počinje bez pretrage, a nova pretraga od prve stranice.
class ReferenceFilterNotifier extends Notifier<ReferenceFilter> {
  @override
  ReferenceFilter build() => const ReferenceFilter();

  void show(ReferenceKind kind) => state = ReferenceFilter(kind: kind);

  void setSearch(String fts) => state = ReferenceFilter(kind: state.kind, fts: fts);

  void goToPage(int page) => state = ReferenceFilter(kind: state.kind, fts: state.fts, page: page);

  void clear() => state = ReferenceFilter(kind: state.kind);
}

final referenceFilterProvider = NotifierProvider.autoDispose<ReferenceFilterNotifier, ReferenceFilter>(
  ReferenceFilterNotifier.new,
);

/// Jedna stranica izabranog šifarnika i njegove izmjene.
class ReferenceList extends AsyncNotifier<PagedResult<ReferenceItem>> {
  @override
  Future<PagedResult<ReferenceItem>> build() {
    final filter = ref.watch(referenceFilterProvider);
    return ref.read(referenceDataRepositoryProvider).getPage(filter.kind, page: filter.page, fts: filter.fts);
  }

  /// Nov zapis je prvi na prvoj stranici bez pretrage, pa se lista vraća na nju.
  Future<ReferenceItem> add(ReferenceKind kind, ReferenceDraft draft) async {
    final item = await ref.read(referenceDataRepositoryProvider).insert(kind, draft);
    if (ref.mounted) {
      ref.read(referenceFilterProvider.notifier).clear();
    }
    return item;
  }

  Future<ReferenceItem> edit(ReferenceKind kind, int id, ReferenceDraft draft) async {
    final item = await ref.read(referenceDataRepositoryProvider).update(kind, id, draft);
    reload();
    return item;
  }

  Future<void> remove(ReferenceKind kind, int id) async {
    await ref.read(referenceDataRepositoryProvider).delete(kind, id);
    reload();
  }

  void reload() {
    if (ref.mounted) {
      ref.invalidateSelf();
    }
  }
}

final referenceListProvider = AsyncNotifierProvider.autoDispose<ReferenceList, PagedResult<ReferenceItem>>(
  ReferenceList.new,
  retry: noRetry,
);
