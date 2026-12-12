import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/reversals/data/reversal_providers.dart';

import '../support/fake_api.dart';

/// Poller bez ekrana: kontejner s lažnim API-jem i sesijom, a broj se prati preko `listen`, kao što ga drži badge.
/// Test ga gasi sam na kraju, jer `addTearDown` dolazi tek poslije provjere da nijedan tajmer nije ostao.
ProviderContainer _container(FakeApi api, {AuthSession? session}) {
  final container = ProviderContainer(
    overrides: [
      sessionStorageProvider.overrideWithValue(FakeSessionStorage(session)),
      httpClientProvider.overrideWithValue(api.client),
    ],
  );
  container.listen(pendingReversalsPollerProvider, (_, _) {});
  return container;
}

/// Pusti sesiju, ponovno pravljenje pollera i odgovor servera.
Future<void> _flush(WidgetTester tester) => tester.pump(const Duration(milliseconds: 1));

void _lifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

const String _path = '/admin/reversal-requests';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized().handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('pročita broj na čekanju odmah, pa ponovo svakih 30 s', (tester) async {
    var count = 4;
    final api = FakeApi({'GET $_path': (_) => pendingCount(count)});
    final container = _container(api, session: adminSession());

    await _flush(tester);
    expect(container.read(pendingReversalsPollerProvider), 4);
    final query = api.sent('GET', _path).single.url.queryParameters;
    expect(query, containsPair('status', 'Pending'));
    expect(query, containsPair('pageSize', '1'));

    count = 6;
    await tester.pump(PendingReversalsPoller.interval);
    expect(container.read(pendingReversalsPollerProvider), 6);
    expect(api.sent('GET', _path), hasLength(2));
    container.dispose();
  });

  testWidgets('dok je prozor skriven ne zove server, a kad se vrati odmah osvježi', (tester) async {
    final api = FakeApi({'GET $_path': (_) => pendingCount(1)});
    final container = _container(api, session: adminSession());
    await _flush(tester);

    _lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.hidden]);
    await tester.pump(PendingReversalsPoller.interval * 3);
    expect(api.sent('GET', _path), hasLength(1));

    _lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await _flush(tester);
    expect(api.sent('GET', _path), hasLength(2));
    container.dispose();
  });

  testWidgets('greška servera ostavlja zadnji broj', (tester) async {
    var fail = false;
    final api = FakeApi({
      'GET $_path': (_) => fail ? json(500, {'message': 'Greška.'}) : pendingCount(3),
    });
    final container = _container(api, session: adminSession());
    await _flush(tester);

    fail = true;
    await tester.pump(PendingReversalsPoller.interval);
    expect(api.sent('GET', _path), hasLength(2));
    expect(container.read(pendingReversalsPollerProvider), 3);
    container.dispose();
  });

  testWidgets('odjava vrati broj na 0 i ugasi polling', (tester) async {
    final api = FakeApi({'GET $_path': (_) => pendingCount(4), 'POST /auth/logout': (_) => http.Response('', 204)});
    final container = _container(api, session: adminSession());
    await _flush(tester);
    expect(container.read(pendingReversalsPollerProvider), 4);

    await container.read(authControllerProvider.notifier).signOut();
    await _flush(tester);
    expect(container.read(pendingReversalsPollerProvider), 0);

    await tester.pump(PendingReversalsPoller.interval * 2);
    expect(api.sent('GET', _path), hasLength(1));
    container.dispose();
  });

  testWidgets('bez prijave ne zove server', (tester) async {
    final api = FakeApi({});
    final container = _container(api);

    await tester.pump(PendingReversalsPoller.interval);

    expect(container.read(pendingReversalsPollerProvider), 0);
    expect(api.requests, isEmpty);
    container.dispose();
  });
}
