import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/features/cards/data/card_providers.dart';
import 'package:torvin_desktop/features/users/data/user_providers.dart';

import '../support/fake_api.dart';

void main() {
  testWidgets('sidebar ima sve grupe modula, a aktivna stavka ima tihu podlogu i crvenu ikonu', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession());

    for (final group in ['Pregled', 'Korisnici i kartice', 'Promet', 'Sistem']) {
      expect(find.text(group), findsOneWidget);
    }
    final item = find.ancestor(of: find.text('Dashboard').first, matching: find.byType(Material)).first;
    final theme = Theme.of(tester.element(find.text('Pregled')));
    expect(tester.widget<Material>(item).color, theme.colorScheme.surfaceContainerHigh);
    final icon = find.descendant(of: item, matching: find.byType(Icon));
    expect(tester.widget<Icon>(icon).color, theme.colorScheme.primary);
  });

  testWidgets('korisnički blok pokazuje administratora, a iz njegovog menija se odjavljuje', (tester) async {
    final api = FakeApi({'POST /auth/logout': (_) => json(204, {})});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    // Stavka u meniju i naslov ekrana; breadcrumba nema
    expect(find.text('Dashboard'), findsNWidgets(2));
    expect(find.text('Admin Torvin'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('AT'), findsOneWidget);
    expect(find.text('Odjava'), findsNothing);

    await tester.tap(find.byTooltip('Korisnički meni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(api.sent('POST', '/auth/logout'), isEmpty);

    await tester.tap(find.byTooltip('Korisnički meni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjavi se'));
    await tester.pumpAndSettle();

    expect(find.text('Unesite podatke administratorskog računa.'), findsOneWidget);
  });

  testWidgets('ekran iz menija se zamijeni odmah, bez animacije', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/audit', session: adminSession());
    expect(find.text('Audit trag'), findsNWidgets(2));

    await tester.tap(find.text('Izvještaji'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Izvještaji'), findsNWidgets(2));
    expect(find.text('Audit trag'), findsOneWidget);
  });

  testWidgets('okvir na najužem prozoru (1280) i u tamnoj temi nema overflowa, s tamnim tokenima v3', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession());
    await tester.tap(find.byType(ThemeModeButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scheme = Theme.of(tester.element(find.text('Pregled'))).colorScheme;
    expect(scheme.brightness, Brightness.dark);
    expect(scheme.surface, const Color(0xFF0B0B0D));
    expect(scheme.outline, const Color(0xFF232327));
  });

  testWidgets('na visini 720 se do zadnje stavke menija dolazi skrolom, a logo ostaje', (tester) async {
    await pumpAdminAt(tester, FakeApi({}), '/dashboard', session: adminSession(), size: const Size(1280, 720));
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Audit trag'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audit trag'));
    await tester.pumpAndSettle();

    expect(find.text('Audit trag'), findsNWidgets(2)); // stavka i naslov
    expect(tester.getTopLeft(find.text('Torvin')).dy, greaterThan(0));
  });

  testWidgets('Poništenja imaju badge broja zahtjeva na čekanju', (tester) async {
    final api = FakeApi({'GET /admin/reversal-requests': (_) => pendingCount(4)});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    expect(find.text('Poništenja'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    final query = api.sent('GET', '/admin/reversal-requests').single.url.queryParameters;
    expect(query['status'], 'Pending');
    expect(query['pageSize'], '1');
  });

  testWidgets('badge se ne crta kad nema zahtjeva na čekanju', (tester) async {
    final api = FakeApi({'GET /admin/reversal-requests': (_) => pendingCount(0)});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession());

    expect(find.text('Poništenja'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  group('promjena vlastite lozinke', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Korisnički meni'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Promijeni lozinku'));
      await tester.pumpAndSettle();
    }

    Future<void> fill(WidgetTester tester, String current, String next, String confirm) async {
      for (final (label, value) in [
        ('Trenutna lozinka', current),
        ('Nova lozinka', next),
        ('Potvrda lozinke', confirm),
      ]) {
        await tester.enterText(find.widgetWithText(TorvinTextField, label), value);
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Promijeni lozinku'));
      await tester.pumpAndSettle();
    }

    testWidgets('uspjeh: novi token se koristi odmah, a admin ostaje prijavljen', (tester) async {
      final api = FakeApi({
        'PUT /me/password': (_) => json(200, {
          'token': 'novi-token',
          'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
          'role': 'Admin',
          'firstName': 'Admin',
          'lastName': 'Torvin',
        }),
      });
      final container = await pumpAdminAt(tester, api, '/dashboard', session: adminSession());
      await openDialog(tester);
      await fill(tester, 'Stara#123', 'Nova#1234', 'Nova#1234');

      expect(jsonDecode(api.sent('PUT', '/me/password').single.body), {
        'currentPassword': 'Stara#123',
        'newPassword': 'Nova#1234',
        'confirmPassword': 'Nova#1234',
      });
      expect(find.byType(TorvinDialog), findsNothing);
      expect(find.text('Lozinka je promijenjena.'), findsOneWidget);
      expect(container.read(authControllerProvider).value!.token, 'novi-token');
      expect((await container.read(sessionStorageProvider).read())!.token, 'novi-token');
      expect(find.text('Admin Torvin'), findsOneWidget);
    });

    testWidgets('pogrešna trenutna lozinka stoji ispod svog polja, a prijava ostaje ista', (tester) async {
      final api = FakeApi({
        'PUT /me/password': (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'currentPassword': ['Trenutna lozinka nije tačna.'],
          },
        }),
      });
      final container = await pumpAdminAt(tester, api, '/dashboard', session: adminSession());
      final token = container.read(authControllerProvider).value!.token;
      await openDialog(tester);
      await fill(tester, 'Pogresna#1', 'Nova#1234', 'Nova#1234');

      expect(find.text('Trenutna lozinka nije tačna.'), findsOneWidget);
      expect(find.byType(TorvinDialog), findsOneWidget);
      expect(container.read(authControllerProvider).value!.token, token);
    });

    testWidgets('slaba nova lozinka i pogrešna potvrda se ne šalju', (tester) async {
      final api = FakeApi({});
      await pumpAdminAt(tester, api, '/dashboard', session: adminSession());
      await openDialog(tester);
      await fill(tester, 'Stara#123', 'kratka', 'druga');

      expect(find.text(Validators.strongPasswordMessage), findsOneWidget);
      expect(find.text(Validators.passwordsMismatchMessage), findsOneWidget);
      expect(api.sent('PUT', '/me/password'), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('otvoren ekran zadrži pretragu i izabran red, a odjava ih poništi', (tester) async {
      final api = FakeApi({
        'GET /admin/cards': (_) => page([]),
        'PUT /me/password': (_) => json(200, {
          'token': 'novi-token',
          'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
          'role': 'Admin',
          'firstName': 'Admin',
          'lastName': 'Torvin',
        }),
        'POST /auth/logout': (_) => json(204, {}),
      });
      final container = await pumpAdminAt(tester, api, '/cards', session: adminSession());
      container.read(cardFilterProvider.notifier).setSearch('Amra');
      container.read(selectedUserProvider.notifier).select(5);
      await tester.pumpAndSettle();
      await openDialog(tester);
      await fill(tester, 'Stara#123', 'Nova#1234', 'Nova#1234');
      expect(container.read(authControllerProvider).value!.token, 'novi-token');
      expect(container.read(cardFilterProvider).fts, 'Amra');
      expect(container.read(selectedUserProvider), 5);

      await tester.tap(find.byTooltip('Korisnički meni'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odjava'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odjavi se'));
      await tester.pumpAndSettle();
      expect(container.read(cardFilterProvider).fts, isEmpty);
      expect(container.read(selectedUserProvider), isNull);
    });
  });
}
