import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_news_repository.dart';

final adminNewsRepositoryProvider = Provider<AdminNewsRepository>(
  (ref) => AdminNewsRepository(ref.watch(apiClientProvider)),
);

/// Filteri tabele obavijesti i stranica. Podrazumijevano su sve obavijesti.
class NewsFilter {
  const NewsFilter({this.published, this.fts = '', this.page = 1});

  /// `true` objavljene, `false` zakazane, `null` sve.
  final bool? published;
  final String fts;
  final int page;

  bool get isDefault => published == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class NewsFilterNotifier extends Notifier<NewsFilter> {
  @override
  NewsFilter build() => const NewsFilter();

  void setPublished(bool? published) => state = NewsFilter(published: published, fts: state.fts);

  void setSearch(String fts) => state = NewsFilter(published: state.published, fts: fts);

  void goToPage(int page) => state = NewsFilter(published: state.published, fts: state.fts, page: page);

  void clear() => state = const NewsFilter();
}

final newsFilterProvider = NotifierProvider.autoDispose<NewsFilterNotifier, NewsFilter>(NewsFilterNotifier.new);

/// Jedna stranica tabele za trenutni filter i izmjene obavijesti.
class NewsList extends AsyncNotifier<PagedResult<NewsResponse>> {
  @override
  Future<PagedResult<NewsResponse>> build() {
    final filter = ref.watch(newsFilterProvider);
    return ref
        .read(adminNewsRepositoryProvider)
        .getPage(page: filter.page, published: filter.published, fts: filter.fts);
  }

  /// Nova obavijest je prva na prvoj stranici bez filtera, pa se lista vraća na nju.
  Future<NewsResponse> create(NewsDraft draft) async {
    final news = await ref.read(adminNewsRepositoryProvider).create(draft);
    if (ref.mounted) {
      ref.read(newsFilterProvider.notifier).clear();
      reload();
    }
    return news;
  }

  Future<NewsResponse> edit(int id, NewsDraft draft) async {
    final news = await ref.read(adminNewsRepositoryProvider).update(id, draft);
    reload();
    return news;
  }

  Future<void> remove(int id) async {
    await ref.read(adminNewsRepositoryProvider).delete(id);
    if (ref.mounted) {
      ref.read(selectedNewsProvider.notifier).select(null);
      reload();
    }
  }

  /// Ponovo učita tabelu, broj u zaglavlju i otvorene detalje.
  void reload() {
    if (ref.mounted) {
      ref.invalidateSelf();
      ref.invalidate(newsCountProvider);
      ref.invalidate(newsDetailProvider);
    }
  }
}

final newsListProvider = AsyncNotifierProvider.autoDispose<NewsList, PagedResult<NewsResponse>>(
  NewsList.new,
  retry: noRetry,
);

/// Broj svih obavijesti u zaglavlju, nezavisno od filtera.
final newsCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminNewsRepositoryProvider).count(),
  retry: noRetry,
);

/// Obavijest čiji su detalji otvoreni desno; `null` kad panel nije otvoren.
class SelectedNews extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? id) => state = id;
}

final selectedNewsProvider = NotifierProvider.autoDispose<SelectedNews, int?>(SelectedNews.new);

final newsDetailProvider = FutureProvider.autoDispose.family<NewsResponse, int>(
  (ref, id) => ref.read(adminNewsRepositoryProvider).getById(id),
  retry: noRetry,
);
