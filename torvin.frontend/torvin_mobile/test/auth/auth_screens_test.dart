import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/main.dart';

import '../support/fake_api.dart';

class _NoSession implements SessionStorage {
  @override
  Future<AuthSession?> read() async => null;

  @override
  Future<void> write(AuthSession session) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  /// Telefon iz dizajna (390×844), bez sesije.
  Future<void> pumpAuth(WidgetTester tester, FakeApi api, String location, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        sessionStorageProvider.overrideWithValue(_NoSession()),
        themeModeStorageProvider.overrideWithValue(FakeThemeModeStorage()),
        httpClientProvider.overrideWithValue(api.client),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TorvinApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TorvinTextField, label);

  testWidgets('pogrešni podaci stoje u okviru iznad polja, a lozinka ima ivicu greške', (tester) async {
    const message = 'Pogrešno korisničko ime ili lozinka.';
    await pumpAuth(tester, FakeApi({'POST /auth/login': (_) => json(400, {'message': message})}), '/login');

    await tester.enterText(field('Korisničko ime ili email'), 'amra');
    await tester.enterText(field('Lozinka'), 'pogresna');
    await tester.ensureVisible(find.text('Prijavi se'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prijavi se'));
    await tester.pumpAndSettle();

    expect(find.text(message), findsOneWidget);
    expect(tester.getTopLeft(find.text(message)).dy, lessThan(tester.getTopLeft(field('Korisničko ime ili email')).dy));
    final password = tester.widget<TextField>(find.descendant(of: field('Lozinka'), matching: find.byType(TextField)));
    expect(password.decoration!.enabledBorder, isNotNull);
  });

  testWidgets('prijava na niskom ekranu i s većim tekstom skrola bez overflowa', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpAuth(tester, FakeApi({}), '/login', size: const Size(360, 640));

    await tester.ensureVisible(find.text('Imam kod za potvrdu emaila'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('novi kod traži samo email, javlja poruku i odbrojava 60 s', (tester) async {
    final api = FakeApi({'POST /auth/resend-verification': (_) => http.Response('', 204)});
    await pumpAuth(tester, api, '/verify-email');

    await tester.ensureVisible(find.text('Pošalji novi kod'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pošalji novi kod'));
    await tester.pumpAndSettle();
    expect(find.text('Email je obavezan.'), findsOneWidget);
    expect(find.text('Kod je obavezan.'), findsNothing);
    expect(api.sent('POST', '/auth/resend-verification'), isEmpty);

    await tester.enterText(field('Email'), 'amra@domena.ba');
    await tester.ensureVisible(find.text('Pošalji novi kod'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pošalji novi kod'));
    await tester.pumpAndSettle();
    expect(api.sent('POST', '/auth/resend-verification'), hasLength(1));
    expect(find.text('Ako nalog čeka potvrdu, poslali smo novi kod.'), findsOneWidget);
    expect(find.text('Novi kod možete zatražiti za 1:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(find.text('Pošalji novi kod'), findsOneWidget);
  });

  testWidgets('u tamnoj temi uređaja auth ostaje svijetao', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpAuth(tester, FakeApi({}), '/verify-email');

    final text = find.text('Nemate kod ili je istekao?');
    expect(Theme.of(tester.element(text)).brightness, Brightness.light);
    expect(tester.widget<Text>(text).style!.color, AppTheme.lightScheme().onSurfaceVariant);
  });

  testWidgets('potvrda emaila na ekranu širine 320 nema overflowa', (tester) async {
    await pumpAuth(tester, FakeApi({}), '/verify-email', size: const Size(320, 640));

    expect(tester.takeException(), isNull);
  });

  testWidgets('hero stoji miran uz "manje pokreta", a inače se pomjera', (tester) async {
    await pumpAuth(tester, FakeApi({}), '/login');
    expect(tester.hasRunningAnimations, isFalse);

    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
  });
}
