import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/app/router/app_router.dart';
import 'package:torvin_desktop/features/reversals/data/reversal_providers.dart';
import 'package:torvin_desktop/main.dart';

/// Sesija u memoriji umjesto Credential Managera i Keychaina, kojih u testu nema.
class FakeSessionStorage implements SessionStorage {
  FakeSessionStorage(this.session);

  AuthSession? session;

  @override
  Future<AuthSession?> read() async => session;

  @override
  Future<void> write(AuthSession value) async => session = value;

  @override
  Future<void> clear() async => session = null;
}

/// Izbor teme u memoriji: aplikacija prati sistem.
class FakeThemeModeStorage implements ThemeModeStorage {
  @override
  Future<ThemeMode?> read() async => null;

  @override
  Future<void> write(ThemeMode value) async {}
}

/// API koji odgovara po "METODA /putanja" i bilježi svaki zahtjev. Ruta koja nije zadana vraća 404, da test odmah
/// pokaže poziv koji nije očekivao.
class FakeApi {
  FakeApi(this.routes);

  final Map<String, FutureOr<http.Response> Function(http.Request request)> routes;
  final List<http.Request> requests = [];

  http.Client get client => MockClient((request) async {
        requests.add(request);
        final handler = routes['${request.method} ${request.url.path}'];
        return handler == null
            ? json(404, {'message': 'Ruta ${request.method} ${request.url.path} nije zadana u testu.'})
            : handler(request);
      });

  List<http.Request> sent(String method, String path) =>
      [for (final request in requests) if (request.method == method && request.url.path == path) request];
}

http.Response json(int statusCode, Object body) =>
    http.Response(jsonEncode(body), statusCode, headers: {'content-type': 'application/json; charset=utf-8'});

/// Stranica liste kakvu vraća server. Poziv s `pageSize=1` čita samo broj za zaglavlje.
http.Response page(List<Object> items, {int? totalCount, int page = 1, int pageSize = 10}) =>
    json(200, {'items': items, 'totalCount': totalCount ?? items.length, 'page': page, 'pageSize': pageSize});

/// Administrator iz seeda, prijavljen sat vremena. `role: 'SystemAdmin'` je administrator sistema.
AuthSession adminSession({String role = 'Admin', bool mustChangePassword = false}) => AuthSession(
      token: 'token-admin',
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      role: role,
      firstName: 'Admin',
      lastName: 'Torvin',
      mustChangePassword: mustChangePassword,
    );

/// Pokrene cijelu admin aplikaciju (bez sesije ili s `session`) na prozoru `size` i otvori `location` kroz pravi
/// router. Podrazumijevani prozor je najuži za koji je admin rađen (1280 px), visine 800.
Future<ProviderContainer> pumpAdminAt(
  WidgetTester tester,
  FakeApi api,
  String location, {
  AuthSession? session,
  Size size = const Size(1280, 800),
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [
    sessionStorageProvider.overrideWithValue(FakeSessionStorage(session)),
    themeModeStorageProvider.overrideWithValue(FakeThemeModeStorage()),
    httpClientProvider.overrideWithValue(api.client),
    pendingReversalsPollerProvider.overrideWith(OneShotPendingReversalsPoller.new),
    ...overrides,
  ]);
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TorvinAdminApp()));
  await tester.pumpAndSettle();
  container.read(routerProvider).go(location);
  await tester.pumpAndSettle();
  return container;
}

/// Poller koji broj na čekanju pročita jednom, bez tajmera od 30 s, koji bi ostao aktivan poslije testa. Sam polling
/// se testira u `pending_reversals_poller_test.dart`.
class OneShotPendingReversalsPoller extends PendingReversalsPoller {
  @override
  int? build() {
    if (ref.watch(authControllerProvider).value == null) {
      return 0;
    }
    Future.microtask(refresh);
    return null;
  }
}

/// Odgovor `GET /admin/reversal-requests` za badge (`pageSize=1`, status na čekanju): samo ukupan broj.
http.Response pendingCount(int count) => json(200, {'items': [], 'totalCount': count, 'page': 1, 'pageSize': 1});
