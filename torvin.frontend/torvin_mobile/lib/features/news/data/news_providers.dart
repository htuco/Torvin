import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

/// Objavljene obavijesti administracije, najnovija prva. Argument je pretraga po naslovu.
class NewsFeed extends PagedNotifier<NewsResponse> {
  NewsFeed(this.fts);

  final String fts;

  @override
  Future<PagedResult<NewsResponse>> fetchPage(int page) async {
    final json = await ref.read(apiClientProvider).get('/news', query: {
      'page': page,
      'pageSize': PagedNotifier.pageSize,
      'fts': fts.isEmpty ? null : fts,
    });
    return PagedResult.fromJson(json!, NewsResponse.fromJson);
  }
}

final newsFeedProvider = AsyncNotifierProvider.autoDispose.family<NewsFeed, PagedList<NewsResponse>, String>(
  NewsFeed.new,
  retry: noRetry,
);

final newsDetailsProvider = FutureProvider.autoDispose.family<NewsResponse, int>(
  (ref, id) async => NewsResponse.fromJson((await ref.read(apiClientProvider).get('/news/$id'))!),
  retry: noRetry,
);

/// Koliko novosti stoji u karuselu na Početnoj.
const latestNewsCount = 3;

/// Najnovije obavijesti za karusel na Početnoj.
final latestNewsProvider = FutureProvider.autoDispose<List<NewsResponse>>((ref) async {
  final json = await ref.read(apiClientProvider).get('/news', query: {'page': 1, 'pageSize': latestNewsCount});
  return PagedResult.fromJson(json!, NewsResponse.fromJson).items;
}, retry: noRetry);
