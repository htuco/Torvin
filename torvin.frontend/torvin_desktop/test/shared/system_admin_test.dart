import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_desktop/shared/system_admin.dart';

import '../support/fake_api.dart';

/// Odluku administratora sistema običan administrator ne mijenja: dugme je onemogućeno uz razlog. On sam i dalje smije.
void main() {
  const card = {
    'id': 8,
    'name': 'Glavna',
    'cardTypeId': 1,
    'cardTypeName': 'Debitna',
    'cardStatusCode': 'Blocked',
    'cardStatusName': 'Blokirana',
    'currencyCode': 'BAM',
    'network': 'Visa',
    'last4Digits': '4821',
    'expiresAt': '2029-08-31',
    'balance': 10.0,
    'isDefault': true,
    'createdAt': '2026-01-12T09:05:00Z',
    'userFirstName': 'Amra',
    'userLastName': 'Hodžić',
    'isBlockedByAdmin': true,
    'isBlockedBySystemAdmin': true,
  };
  const user = {
    'id': 4,
    'firstName': 'Amra',
    'lastName': 'Hodžić',
    'email': 'amra@mail.ba',
    'phoneNumber': null,
    'status': 'Blocked',
    'cardCount': 0,
    'createdAt': '2026-01-12T09:00:00Z',
    'lastLoginAt': null,
  };
  const news = {
    'id': 3,
    'title': 'Održavanje',
    'content': 'Aplikacija neće biti dostupna.',
    'imageUrl': '/news/3/image?v=1',
    'publishedAt': '2026-05-04T10:00:00Z',
    'isPublished': true,
    'authorName': 'Mirza Hadžić',
    'isAuthorSystemAdmin': true,
  };
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  FakeApi api() => FakeApi({
    'GET /admin/cards': (_) => page([card]),
    'GET /admin/cards/8': (_) => json(200, card),
    'GET /admin/users': (_) => page([user]),
    'GET /admin/users/4': (_) => json(200, {
      'user': user,
      'balances': <Object>[],
      'cards': <Object>[],
      'recentTransactions': <Object>[],
      'isBlockedBySystemAdmin': true,
    }),
    'GET /admin/news': (_) => page([news]),
    'GET /admin/news/3': (_) => json(200, news),
    'GET /news/3/image': (_) => http.Response.bytes(png, 200),
  });

  for (final (path, row, buttons, reason) in [
    (
      '/cards',
      find.text('Amra Hodžić'),
      ['Promijeni status'],
      'Karticu je blokirao administrator sistema, pa njen status mijenja samo on.',
    ),
    (
      '/users',
      find.text('Amra Hodžić'),
      ['Aktiviraj'],
      'Korisnika je blokirao administrator sistema, pa ga aktivira samo on.',
    ),
    (
      '/news',
      find.text('Održavanje'),
      ['Uredi', 'Obriši'],
      'Obavijest je objavio administrator sistema, pa je mijenja samo on.',
    ),
  ]) {
    for (final role in ['Admin', 'SystemAdmin']) {
      testWidgets('$path: $role', (tester) async {
        await pumpAdminAt(tester, api(), path, session: adminSession(role: role), size: const Size(1440, 900));
        await tester.tap(row.first);
        await tester.pumpAndSettle();

        final allowed = role == 'SystemAdmin';
        for (final label in buttons) {
          final button = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label));
          expect(button.onPressed, allowed ? isNotNull : isNull, reason: label);
        }
        expect(find.byTooltip(reason), allowed ? findsNothing : findsNWidgets(buttons.length));
        if (path != '/users' && !allowed) {
          expect(find.byType(SystemAdminStar), findsWidgets);
        }
      });
    }
  }
}
