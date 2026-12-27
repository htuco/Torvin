import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/notifications/data/notification_providers.dart';
import 'package:torvin_mobile/features/notifications/data/notification_response.dart';

import '../support/fake_api.dart';

AuthSession _session() => AuthSession(
      token: 'token-123',
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      role: 'User',
      firstName: 'Amra',
      lastName: 'Hodžić',
    );

/// Poller bez ekrana: kontejner s lažnim API-jem i sesijom, a broj se prati preko `listen`, kao što ga drži badge.
/// Test ga gasi sam na kraju, jer `addTearDown` dolazi tek poslije provjere da nijedan tajmer nije ostao.
ProviderContainer _container(FakeApi api, {AuthSession? session}) {
  final container = ProviderContainer(overrides: [
    sessionStorageProvider.overrideWithValue(FakeSessionStorage(session)),
    httpClientProvider.overrideWithValue(api.client),
  ]);
  container.listen(notificationPollerProvider, (_, _) {});
  return container;
}

/// Pusti sesiju, ponovno pravljenje pollera i odgovor servera. Riverpod ponovno pravljenje zakaže tajmerom, pa samo
/// `pump()` bez vremena nije dovoljan.
Future<void> _flush(WidgetTester tester) => tester.pump(const Duration(milliseconds: 1));

/// Aplikacija ide u pozadinu ili se vraća, istim redom stanja kao na telefonu.
void _lifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized().handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('pročita broj odmah, pa ponovo svakih 30 s', (tester) async {
    var count = 2;
    final api = FakeApi({'GET /notifications/unread-count': (_) => json(200, {'count': count})});
    final container = _container(api, session: _session());

    await _flush(tester);
    expect(container.read(notificationPollerProvider), 2);
    expect(api.sent('GET', '/notifications/unread-count'), hasLength(1));

    // Prvo čitanje nije nova notifikacija, a svaki rast poslije njega jeste
    expect(container.read(newNotificationsProvider), 0);

    count = 5;
    await tester.pump(NotificationPoller.interval);
    expect(container.read(notificationPollerProvider), 5);
    expect(container.read(newNotificationsProvider), 1);
    expect(api.sent('GET', '/notifications/unread-count'), hasLength(2));
    container.dispose();
  });

  testWidgets('u pozadini ne zove server, a pri povratku odmah osvježi', (tester) async {
    final api = FakeApi({'GET /notifications/unread-count': (_) => json(200, {'count': 1})});
    final container = _container(api, session: _session());
    await _flush(tester);

    _lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
    await tester.pump(NotificationPoller.interval * 3);
    expect(api.sent('GET', '/notifications/unread-count'), hasLength(1));

    _lifecycle(tester, [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await _flush(tester);
    expect(api.sent('GET', '/notifications/unread-count'), hasLength(2));
    container.dispose();
  });

  testWidgets('greška servera ostavlja zadnji broj', (tester) async {
    var fail = false;
    final api = FakeApi({
      'GET /notifications/unread-count': (_) => fail ? json(500, {'message': 'Greška.'}) : json(200, {'count': 3}),
    });
    final container = _container(api, session: _session());
    await _flush(tester);

    fail = true;
    await tester.pump(NotificationPoller.interval);
    expect(api.sent('GET', '/notifications/unread-count'), hasLength(2));
    expect(container.read(notificationPollerProvider), 3);
    container.dispose();
  });

  testWidgets('odjava vrati broj na 0 i ugasi polling, pa sljedeći korisnik ne vidi broj prethodnog', (tester) async {
    final api = FakeApi({
      'GET /notifications/unread-count': (_) => json(200, {'count': 4}),
      'POST /auth/logout': (_) => http.Response('', 204),
    });
    final container = _container(api, session: _session());
    await _flush(tester);
    expect(container.read(notificationPollerProvider), 4);

    await container.read(authControllerProvider.notifier).signOut();
    await _flush(tester);
    expect(container.read(notificationPollerProvider), 0);

    await tester.pump(NotificationPoller.interval * 2);
    expect(api.sent('GET', '/notifications/unread-count'), hasLength(1));
    container.dispose();
  });

  testWidgets('bez prijave ne zove server', (tester) async {
    final api = FakeApi({});
    final container = _container(api);

    await tester.pump(NotificationPoller.interval);

    expect(container.read(notificationPollerProvider), 0);
    expect(api.requests, isEmpty);
    container.dispose();
  });

  testWidgets('označi sve vraća broj na 0, a jedna osvježi broj sa servera', (tester) async {
    var count = 4;
    final api = FakeApi({
      'GET /notifications/unread-count': (_) => json(200, {'count': count}),
      'POST /notifications/read-all': (_) => http.Response('', 204),
      'POST /notifications/9/read': (_) => json(200, _notificationJson(id: 9, isRead: true)),
    });
    final container = _container(api, session: _session());
    await _flush(tester);
    expect(container.read(notificationPollerProvider), 4);

    count = 3;
    final read = await container.read(notificationPollerProvider.notifier).markRead(9);
    expect(read.isRead, isTrue);
    expect(container.read(notificationPollerProvider), 3);

    await container.read(notificationPollerProvider.notifier).markAllRead();
    expect(container.read(notificationPollerProvider), 0);
    expect(api.sent('POST', '/notifications/read-all'), hasLength(1));
    container.dispose();
  });

  test('model čita sve vrste notifikacija s backenda', () {
    final notification = NotificationResponse.fromJson(_notificationJson(type: 'TransactionReversed'));

    expect(notification.type, NotificationType.transactionReversed);
    expect(notification.relatedEntityId, 12);
    expect(notification.readAt, isNull);
    for (final type in NotificationType.values) {
      expect(NotificationType.fromApi(type.apiName), type);
    }
    expect(() => NotificationType.fromApi('Nepoznato'), throwsFormatException);
  });
}

Map<String, dynamic> _notificationJson({int id = 1, bool isRead = false, String type = 'TransactionReceived'}) => {
      'id': id,
      'type': type,
      'title': 'Primljen novac',
      'message': 'Marko Petrović vam je poslao 20,00 BAM.',
      'isRead': isRead,
      'readAt': isRead ? '2026-12-06T10:00:00Z' : null,
      'relatedEntityId': 12,
      'createdAt': '2026-12-06T09:00:00Z',
    };
