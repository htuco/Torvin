import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/app/router/app_router.dart';
import 'package:torvin_desktop/features/auth/presentation/admin_auth_frame.dart';

import '../support/fake_api.dart';

Map<String, dynamic> _login({required bool mustChange}) => {
  'token': mustChange ? 'privremeni' : 'pravi',
  'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
  'role': 'Admin',
  'firstName': 'Ana',
  'lastName': 'Anić',
  'mustChangePassword': mustChange,
};

void main() {
  const title = 'Nova lozinka';

  Future<void> fill(WidgetTester tester, {String current = 'Privremena#1', String next = 'Moja#1234'}) async {
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Privremena lozinka'), current);
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Nova lozinka'), next);
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Potvrda lozinke'), next);
    await tester.tap(find.text('Postavi lozinku'));
    await tester.pumpAndSettle();
  }

  testWidgets('prva prijava vodi na promjenu lozinke, drugi ekrani su zatvoreni, a poslije promjene otvara se početna', (
    tester,
  ) async {
    final api = FakeApi({
      'POST /auth/login': (_) => json(200, _login(mustChange: true)),
      'PUT /me/password': (_) => json(200, _login(mustChange: false)),
    });
    final container = await pumpAdminAt(tester, api, '/dashboard');
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Korisničko ime ili email'), 'ana.anic');
    await tester.enterText(find.widgetWithText(TorvinTextField, 'Lozinka'), 'Privremena#1');
    await tester.tap(find.text('Prijavi se'));
    await tester.pumpAndSettle();
    expect(find.text(title), findsWidgets);

    container.read(routerProvider).go('/users');
    await tester.pumpAndSettle();
    expect(find.byType(AdminAuthFrame), findsOneWidget);
    expect(api.sent('GET', '/admin/users'), isEmpty);

    await fill(tester);
    expect(jsonDecode(api.sent('PUT', '/me/password').single.body), {
      'currentPassword': 'Privremena#1',
      'newPassword': 'Moja#1234',
      'confirmPassword': 'Moja#1234',
    });
    expect(find.byType(AdminAuthFrame), findsNothing);
    expect(find.text('Dashboard'), findsWidgets);
    expect(container.read(authControllerProvider).value!.token, 'pravi');
  });

  testWidgets('greška polja stoji ispod polja, a ostale u okviru iznad', (tester) async {
    var status = 400;
    final api = FakeApi({
      'PUT /me/password': (_) => status == 400
          ? json(400, {
              'message': 'Podaci nisu ispravni.',
              'errors': {
                'newPassword': ['Nova lozinka ne smije biti jedna od zadnje tri.'],
              },
            })
          : json(503, {'message': 'Servis nije dostupan.'}),
    });
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(mustChangePassword: true));

    await fill(tester);
    expect(find.text('Nova lozinka ne smije biti jedna od zadnje tri.'), findsOneWidget);
    expect(find.byType(AdminAuthError), findsNothing);

    status = 503;
    await fill(tester, next: 'Druga#1234');
    expect(find.byType(AdminAuthError), findsOneWidget);
  });

  testWidgets('može se odjaviti umjesto promjene', (tester) async {
    final api = FakeApi({'POST /auth/logout': (_) => json(204, {})});
    await pumpAdminAt(tester, api, '/dashboard', session: adminSession(mustChangePassword: true));

    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjavi se'));
    await tester.pumpAndSettle();

    expect(find.text('Prijavi se'), findsOneWidget);
  });
}
