import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/system_admin.dart';

import '../support/fake_api.dart';

const String _path = '/system/administrators';
const String _password = 'Xy7#kLmn2Pqr9!tz';

/// ID iz odgovora servera koji se ne smije naći na ekranu (upute §6).
const int _id = 7731;

Map<String, dynamic> _admin({bool isActive = true, bool system = false, bool mustChange = false}) => {
  'id': system ? _id + 1 : _id,
  'firstName': system ? 'Mirza' : 'Ana',
  'lastName': system ? 'Hadžić' : 'Anić',
  'username': system ? 'system' : 'ana.anic',
  'email': system ? 'system@torvin.local' : 'ana.anic@torvin.local',
  'isActive': isActive,
  'isSystemAdmin': system,
  'mustChangePassword': mustChange,
  'createdAt': '2026-12-26T10:00:00Z',
  'lastLoginAt': null,
};

class _Server {
  bool isActive = true;
  http.Response? rejection;

  late final FakeApi api = FakeApi({
    'GET $_path': (_) => page([_admin(isActive: isActive), _admin(system: true)]),
    'POST $_path': (_) =>
        rejection ?? json(201, {'administrator': _admin(mustChange: true), 'temporaryPassword': _password}),
    'POST $_path/$_id/password': (_) =>
        json(200, {'administrator': _admin(mustChange: true), 'temporaryPassword': _password}),
    'POST $_path/$_id/deactivate': (_) {
      isActive = false;
      return json(200, _admin(isActive: false));
    },
    'POST $_path/$_id/activate': (_) {
      isActive = true;
      return json(200, _admin());
    },
  });
}

Future<void> _open(WidgetTester tester, _Server server, {Size size = const Size(1440, 900)}) => pumpAdminAt(
  tester,
  server.api,
  '/administrators',
  session: adminSession(role: 'SystemAdmin'),
  size: size,
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _inDialog(Finder finder) => find.descendant(of: find.byType(TorvinDialog), matching: finder);

Future<void> _fill(WidgetTester tester, {String username = 'ana.anic', String email = 'ana.anic@torvin.local'}) async {
  for (final (label, value) in [
    ('Ime', 'Ana'),
    ('Prezime', 'Anić'),
    ('Korisničko ime', username),
    ('E-mail', email),
  ]) {
    await tester.enterText(_inDialog(find.widgetWithText(TorvinTextField, label)), value);
  }
  await _tap(tester, find.text('Dodaj administratora'));
}

void main() {
  testWidgets('dodavanje šalje podatke, a privremena lozinka se vidi i kopira samo dok je dijalog otvoren', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Novi administrator'));
    await _fill(tester);

    expect(jsonDecode(server.api.sent('POST', _path).single.body), {
      'firstName': 'Ana',
      'lastName': 'Anić',
      'username': 'ana.anic',
      'email': 'ana.anic@torvin.local',
    });
    expect(find.text(_password), findsOneWidget);
    await _tap(tester, find.byTooltip('Kopiraj lozinku'));
    expect(copied, _password);
    expect(find.byTooltip('Kopirano'), findsOneWidget);

    // Slučajan klik van dijaloga i Esc ne smiju izgubiti lozinku
    await tester.tapAt(const Offset(5, 5));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text(_password), findsOneWidget);

    await _tap(tester, find.text('Gotovo'));
    expect(find.text(_password), findsNothing);
    expect(find.text('Administrator Ana Anić je dodan.'), findsOneWidget);
  });

  testWidgets('X s unesenim podacima pita i ne šalje ništa', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Novi administrator'));
    await tester.enterText(_inDialog(find.widgetWithText(TorvinTextField, 'Ime')), 'Ana');
    await tester.pump();
    await _tap(tester, find.byTooltip('Zatvori'));
    expect(find.text('Odbaciti izmjene?'), findsOneWidget);
    await _tap(tester, find.text('Odbaci'));
    expect(find.byType(TorvinDialog), findsNothing);
    expect(server.api.sent('POST', _path), isEmpty);
  });

  testWidgets('neispravan unos se ne šalje, a zauzeto ime i email stoje ispod svojih polja', (tester) async {
    final server = _Server()
      ..rejection = json(400, {
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'username': ['Korisničko ime je zauzeto.'],
          'email': ['Email je već registrovan.'],
        },
      });
    await _open(tester, server);
    await _tap(tester, find.text('Novi administrator'));

    await _fill(tester, username: 'a b', email: 'bez-domene');
    expect(find.text(Validators.usernameMessage), findsOneWidget);
    expect(find.text(Validators.emailMessage), findsOneWidget);
    expect(server.api.sent('POST', _path), isEmpty);

    await _fill(tester);
    expect(find.text('Korisničko ime je zauzeto.'), findsOneWidget);
    expect(find.text('Email je već registrovan.'), findsOneWidget);
    expect(find.text(_password), findsNothing);
  });

  testWidgets('nova lozinka traži potvrdu i prikaže se jednom', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Ana Anić'));
    await _tap(tester, find.text('Nova lozinka'));
    expect(server.api.sent('POST', '$_path/$_id/password'), isEmpty);

    await _tap(tester, find.text('Postavi novu lozinku'));

    expect(server.api.sent('POST', '$_path/$_id/password'), hasLength(1));
    expect(find.text(_password), findsOneWidget);
  });

  testWidgets('deaktivacija traži razlog, pa se isti red može aktivirati', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Ana Anić'));
    await _tap(tester, find.text('Deaktiviraj'));
    await _tap(tester, _inDialog(find.text('Deaktiviraj')));
    expect(server.api.sent('POST', '$_path/$_id/deactivate'), isEmpty);

    await tester.enterText(_inDialog(find.byType(TextField)), 'Više ne radi u timu.');
    await _tap(tester, _inDialog(find.text('Deaktiviraj')));
    expect(jsonDecode(server.api.sent('POST', '$_path/$_id/deactivate').single.body), {
      'reason': 'Više ne radi u timu.',
    });
    expect(find.text('Deaktiviran'), findsNWidgets(2)); // red i panel

    await _tap(tester, find.text('Aktiviraj'));
    await _tap(tester, _inDialog(find.text('Aktiviraj')));
    expect(server.api.sent('POST', '$_path/$_id/activate'), hasLength(1));
    expect(find.text('Deaktiviran'), findsNothing);
  });

  testWidgets('račun administratora sistema ima zvjezdicu, a akcije su onemogućene uz razlog', (tester) async {
    final server = _Server();
    await _open(tester, server);
    final row = find.ancestor(of: find.text('Mirza Hadžić'), matching: find.byType(StarredName)).first;
    expect(find.descendant(of: row, matching: find.byType(SystemAdminStar)), findsOneWidget);

    await _tap(tester, find.text('Mirza Hadžić'));
    for (final label in ['Nova lozinka', 'Deaktiviraj']) {
      expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label)).onPressed, isNull);
    }
    expect(find.byTooltip('Račun administratora sistema se ne mijenja ovdje.'), findsNWidgets(2));
  });

  testWidgets('pretraga i status idu na server, a ID se ne prikazuje', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await tester.enterText(find.byType(TextField).first, 'ana');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    await _tap(tester, find.text('Svi statusi'));
    await _tap(tester, find.text('Deaktivirani').last);

    final query = server.api.sent('GET', _path).last.url.queryParameters;
    expect(query['fts'], 'ana');
    expect(query['isActive'], 'false');
    expect(find.textContaining('$_id'), findsNothing);
  });

  testWidgets('običan administrator nema stavku u meniju, a ruta ga vraća na početnu', (tester) async {
    final server = _Server();
    await pumpAdminAt(tester, server.api, '/administrators', session: adminSession());

    expect(find.text('Administratori'), findsNothing);
    expect(find.text('Dashboard'), findsNWidgets(2));
    expect(server.api.sent('GET', _path), isEmpty);
    expect(find.byType(SystemAdminStar), findsNothing);
  });

  testWidgets('korisnički blok administratora sistema ima zvjezdicu i ulogu', (tester) async {
    await _open(tester, _Server());

    final name = find.ancestor(of: find.text('Admin Torvin'), matching: find.byType(StarredName));
    expect(find.descendant(of: name, matching: find.byType(SystemAdminStar)), findsOneWidget);
    expect(find.text('Administrator sistema'), findsOneWidget);
  });

  testWidgets('na 1280×720 i u tamnoj temi nema overflowa, ni s panelom i formom', (tester) async {
    await _open(tester, _Server(), size: const Size(1280, 720));
    await _tap(tester, find.byType(ThemeModeButton));
    await _tap(tester, find.text('Mirza Hadžić'));
    expect(tester.takeException(), isNull);
    await _tap(tester, find.text('Novi administrator'));
    await _tap(tester, find.text('Dodaj administratora'));
    expect(tester.takeException(), isNull);
  });
}
