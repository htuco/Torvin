import 'package:torvin_core/torvin_core.dart';

import 'notification_response.dart';

/// Pozivi `/notifications/*` prijavljenog korisnika. Server uzima korisnika iz tokena.
class NotificationsRepository {
  const NotificationsRepository(this._api);

  final ApiClient _api;

  /// Najnovija notifikacija je prva (sort na serveru). `unreadOnly: false` daje sve.
  Future<PagedResult<NotificationResponse>> getPage({
    required int page,
    bool unreadOnly = false,
    String fts = '',
  }) async {
    final json = await _api.get('/notifications', query: {
      'page': page,
      'pageSize': PagedNotifier.pageSize,
      'unreadOnly': unreadOnly ? true : null,
      'fts': fts.isEmpty ? null : fts,
    });
    return PagedResult.fromJson(json!, NotificationResponse.fromJson);
  }

  Future<int> unreadCount() async => (await _api.get('/notifications/unread-count'))!['count'] as int;

  /// Već pročitana ostaje kakva jeste, pa se poziv smije ponoviti.
  Future<NotificationResponse> markRead(int id) async =>
      NotificationResponse.fromJson((await _api.post('/notifications/$id/read'))!);

  Future<void> markAllRead() async => _api.post('/notifications/read-all');
}
