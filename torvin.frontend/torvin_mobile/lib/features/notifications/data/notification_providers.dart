import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'notification_response.dart';
import 'notifications_repository.dart';

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) => NotificationsRepository(ref.watch(apiClientProvider)));

/// Filter liste: samo nepročitane i tekst iz naslova ili poruke.
typedef NotificationFilter = ({bool unreadOnly, String fts});

/// Moje notifikacije, najnovija prva.
class NotificationList extends PagedNotifier<NotificationResponse> {
  NotificationList(this.filter);

  final NotificationFilter filter;

  @override
  Future<PagedResult<NotificationResponse>> fetchPage(int page) =>
      ref.read(notificationsRepositoryProvider).getPage(page: page, unreadOnly: filter.unreadOnly, fts: filter.fts);
}

final notificationListProvider =
    AsyncNotifierProvider.autoDispose.family<NotificationList, PagedList<NotificationResponse>, NotificationFilter>(
  NotificationList.new,
  retry: noRetry,
);

/// Broj nepročitanih za badge, osvježen pollingom svakih 30 s dok je aplikacija na ekranu. U pozadini polling staje,
/// a kad se aplikacija vrati, broj se odmah osvježi. Bez prijave ne radi ništa i broj je 0.
class NotificationPoller extends Notifier<int> {
  static const Duration interval = Duration(seconds: 30);

  Timer? _timer;

  @override
  int build() {
    // Nova prijava (ili odjava) pravi poller iznova, pa broj prethodnog korisnika ne ostaje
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
    return 0;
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
      final count = await ref.read(notificationsRepositoryProvider).unreadCount();
      if (ref.mounted) {
        state = count;
      }
    } on ApiException {
      return;
    }
  }

  /// Označi jednu kao pročitanu i odmah osvježi broj.
  Future<NotificationResponse> markRead(int id) async {
    final notification = await ref.read(notificationsRepositoryProvider).markRead(id);
    await refresh();
    return notification;
  }

  Future<void> markAllRead() async {
    await ref.read(notificationsRepositoryProvider).markAllRead();
    if (ref.mounted) {
      state = 0;
    }
  }
}

final notificationPollerProvider = NotifierProvider.autoDispose<NotificationPoller, int>(NotificationPoller.new);
