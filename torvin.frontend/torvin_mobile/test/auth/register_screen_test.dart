import 'dart:convert';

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
  Future<void> pumpRegister(WidgetTester tester, FakeApi api, {Size size = const Size(390, 844)}) async {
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
    container.read(routerProvider).go('/register');
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TorvinTextField, label);

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> fillToPassword(WidgetTester tester, {String phone = ''}) async {
    await tester.enterText(field('Ime'), 'Amra');
    await tester.enterText(field('Prezime'), 'Hodžić');
    await tester.enterText(field('Telefon (nije obavezan)'), phone);
    await tap(tester, 'Nastavi');
    await tester.enterText(field('Korisničko ime'), 'amra.h');
    await tester.enterText(field('Email'), 'amra@domena.ba');
    await tap(tester, 'Nastavi');
    await tester.enterText(field('Lozinka'), 'Lozinka1!');
    await tester.enterText(field('Potvrda lozinke'), 'Lozinka1!');
    await tester.pumpAndSettle();
  }

  testWidgets('"Nastavi" provjerava samo polja koraka, a unos ostaje pri povratku', (tester) async {
    await pumpRegister(tester, FakeApi({}));

    await tap(tester, 'Nastavi');
    expect(find.text('Korak 1 od 4'), findsOneWidget);
    expect(find.text('Ime je obavezno.'), findsOneWidget);

    await tester.enterText(field('Ime'), 'Amra');
    await tester.enterText(field('Prezime'), 'Hodžić');
    await tap(tester, 'Nastavi');
    expect(find.text('Korak 2 od 4'), findsOneWidget);
    expect(find.text('Email je obavezan.'), findsNothing);

    await tap(tester, 'Nazad');
    expect(find.text('Korak 1 od 4'), findsOneWidget);
    expect(find.widgetWithText(TorvinTextField, 'Hodžić'), findsWidgets);
    expect(find.text('Amra'), findsWidgets);
  });

  testWidgets('sistemsko "nazad" vraća korak unazad', (tester) async {
    await pumpRegister(tester, FakeApi({}));
    await tester.enterText(field('Ime'), 'Amra');
    await tester.enterText(field('Prezime'), 'Hodžić');
    await tap(tester, 'Nastavi');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Korak 1 od 4'), findsOneWidget);
  });

  testWidgets('zauzeto korisničko ime vraća na korak 2, a telefon ide s pozivnim brojem', (tester) async {
    final api = FakeApi({
      'POST /auth/register': (_) => json(400, {
            'message': 'Provjerite unesene podatke.',
            'errors': {
              'username': ['Korisničko ime je zauzeto.'],
            },
          }),
    });
    await pumpRegister(tester, api);
    await fillToPassword(tester, phone: '061 234 567');
    expect(find.text('Lozinke se poklapaju'), findsOneWidget);

    await tap(tester, 'Registruj se');

    expect(find.text('Korak 2 od 4'), findsOneWidget);
    expect(find.text('Korisničko ime je zauzeto.'), findsOneWidget);
    final body = jsonDecode(api.requests.single.body) as Map<String, dynamic>;
    expect(body['phoneNumber'], '+387 61 234 567');
  });

  testWidgets('"Potvrdi" se uključuje tek sa 6. cifrom, a novi kod čeka 60 s', (tester) async {
    final api = FakeApi({
      'POST /auth/register': (_) => json(201, {'message': 'Poslali smo kod.'}),
      'POST /auth/resend-verification': (_) => http.Response('', 204),
    });
    await pumpRegister(tester, api);
    await fillToPassword(tester);
    await tap(tester, 'Registruj se');
    FilledButton confirm() => tester.widget<FilledButton>(find.byType(FilledButton));
    final code = find.descendant(of: find.byType(OtpField), matching: find.byType(TextField));

    expect(find.text('Novi kod možete zatražiti za 1:00'), findsOneWidget);
    await tester.enterText(code, '12345');
    await tester.pump();
    expect(confirm().onPressed, isNull);
    await tester.enterText(code, '123456');
    await tester.pump();
    expect(confirm().onPressed, isNotNull);

    await tester.pump(const Duration(seconds: 61));
    await tap(tester, 'Pošalji novi kod');
    expect(api.requests.last.url.path, '/auth/resend-verification');
    expect(find.text('Novi kod možete zatražiti za 1:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('koraci na ekranu širine 320 s većim tekstom nemaju overflowa', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpRegister(tester, FakeApi({}), size: const Size(320, 640));

    await fillToPassword(tester);

    expect(find.text('Korak 3 od 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
