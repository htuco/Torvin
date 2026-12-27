import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/profile/data/profile_providers.dart';

import '../support/fake_api.dart';

/// Vraća zadane bajtove umjesto kamere i galerije.
class FakePhotoPicker implements ProfilePhotoPicker {
  FakePhotoPicker(this.bytes);

  final Uint8List? bytes;
  final List<ImageSource> sources = [];

  @override
  Future<Uint8List?> pick(ImageSource source) async {
    sources.add(source);
    return bytes;
  }
}

/// Najmanji ispravan PNG (1×1), da ga `Image.memory` može prikazati.
final Uint8List png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  Future<ProviderContainerRef> open(WidgetTester tester, FakeApi fake, {FakePhotoPicker? picker}) async {
    final container = await pumpAt(
      tester,
      fake,
      '/profile',
      overrides: [profilePhotoPickerProvider.overrideWithValue(picker ?? FakePhotoPicker(null))],
    );
    return (token: () => container.read(authControllerProvider).value?.token);
  }

  Future<void> tapText(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> tapCamera(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Promijeni sliku'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(TorvinTextField)),
    matching: find.byType(TextField),
  );

  testWidgets('prikazuje podatke, validira ispod polja i snima samo izmijenjeno', (tester) async {
    final fake = FakeApi({'PUT /me': (_) => json(200, profileJson(firstName: 'Amina'))});
    await open(tester, fake);

    expect(find.text('amra@torvin.local'), findsOneWidget);
    expect(find.text('Sačuvaj'), findsNothing);

    await tester.enterText(field('Ime'), '');
    await tester.pumpAndSettle();
    await tapText(tester, 'Sačuvaj');
    expect(find.text('Ime je obavezno.'), findsOneWidget);
    expect(fake.sent('PUT', '/me'), isEmpty);

    await tester.enterText(field('Ime'), 'Amina');
    await tester.pumpAndSettle();
    await tapText(tester, 'Sačuvaj');

    expect(jsonDecode(fake.sent('PUT', '/me').single.body), {
      'firstName': 'Amina',
      'lastName': 'Hodžić',
      'phoneNumber': null,
    });
    expect(find.text('Profil je sačuvan.'), findsOneWidget);
  });

  testWidgets('domaći broj se uređuje bez pozivnog, "Poništi" vraća, a snima se s pozivnim', (tester) async {
    final fake = FakeApi({
      'GET /me': (_) => json(200, profileJson()..['phoneNumber'] = '+387 61 111 222'),
      'PUT /me': (_) => json(200, profileJson()),
    });
    await open(tester, fake);
    // Labela ima dodatak "(opciono)", pa se traži po početku
    final phone = find.descendant(
      of: find.ancestor(of: find.textContaining('Telefon'), matching: find.byType(TorvinTextField)),
      matching: find.byType(TextField),
    );
    expect(find.text('61 111 222'), findsOneWidget);

    await tester.enterText(phone, '062 333 444');
    await tester.pumpAndSettle();
    await tapText(tester, 'Poništi');
    expect(find.text('61 111 222'), findsOneWidget);
    expect(find.text('Sačuvaj'), findsNothing);

    await tester.enterText(phone, '062 333 444');
    await tester.pumpAndSettle();
    await tapText(tester, 'Sačuvaj');

    expect((jsonDecode(fake.sent('PUT', '/me').single.body) as Map)['phoneNumber'], '+387 62 333 444');
    // Forma prati ono što je server vratio, pa nema šta poništiti
    expect(find.text('Sačuvaj'), findsNothing);
  });

  testWidgets('lozinka se otvara na zahtjev, greška servera je ispod polja, a uspjeh mijenja token', (tester) async {
    var wrong = true;
    final fake = FakeApi({
      'PUT /me/password': (_) => wrong
          ? json(400, {
              'message': 'Provjerite polja.',
              'errors': {
                'currentPassword': ['Trenutna lozinka nije ispravna.'],
              },
            })
          : json(200, {
              'token': 'novi-token',
              'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
              'role': 'User',
              'firstName': 'Amra',
              'lastName': 'Hodžić',
            }),
    });
    final session = await open(tester, fake);
    expect(find.text('Trenutna lozinka'), findsNothing);

    await tapText(tester, 'Izmijeni lozinku');
    await tester.enterText(field('Trenutna lozinka'), 'Stara.123');
    await tester.enterText(field('Nova lozinka'), 'Nova.Lozinka.1');
    await tester.enterText(field('Potvrda lozinke'), 'Nova.Lozinka.1');
    await tapText(tester, 'Promijeni lozinku');
    expect(find.text('Trenutna lozinka nije ispravna.'), findsOneWidget);
    expect(session.token(), 'token-123');

    wrong = false;
    await tester.enterText(field('Trenutna lozinka'), 'Stara.1234');
    await tapText(tester, 'Promijeni lozinku');

    expect(session.token(), 'novi-token');
    expect(find.text('Trenutna lozinka'), findsNothing);
  });

  testWidgets('odlazak s ekrana usred promjene lozinke ne gubi novi token', (tester) async {
    final fake = FakeApi({
      'GET /dashboard': (_) => json(200, dashboardJson()),
      'PUT /me/password': (_) => json(200, {
        'token': 'novi-token',
        'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
        'role': 'User',
        'firstName': 'Amra',
        'lastName': 'Hodžić',
      }),
    }, delay: const Duration(seconds: 1));
    final container = await pumpAt(tester, fake, '/dashboard');
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapText(tester, 'Izmijeni lozinku');
    await tester.enterText(field('Trenutna lozinka'), 'Stara.1234');
    await tester.enterText(field('Nova lozinka'), 'Nova.Lozinka.1');
    await tester.enterText(field('Potvrda lozinke'), 'Nova.Lozinka.1');
    await tester.ensureVisible(find.text('Promijeni lozinku'));
    await tester.pump();
    await tester.tap(find.text('Promijeni lozinku'));
    await tester.pump();

    await tester.tap(find.byType(BackButton));
    // Prelaz se završi i ekran nestane prije nego što stigne odgovor (1 s)
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(TorvinTextField), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.byType(TorvinTextField), findsNothing);
    expect(container.read(authControllerProvider).value?.token, 'novi-token');
    // Početna poslije povratka još čeka svoje odgovore
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('slika iz galerije se šalje kao multipart s tipom po sadržaju', (tester) async {
    final picker = FakePhotoPicker(png);
    final fake = FakeApi({'PUT /me/photo': (_) => json(200, profileJson())});
    await open(tester, fake, picker: picker);

    await tapCamera(tester);
    await tapText(tester, 'Izaberi iz galerije');

    expect(picker.sources, [ImageSource.gallery]);
    final body = latin1.decode(fake.sent('PUT', '/me/photo').single.bodyBytes);
    expect(body, contains('content-type: image/png'));
    expect(body, contains('name="image"'));
  });

  test('tip slike se određuje po prvim bajtovima, a ostalo se odbija', () {
    expect(photoUpload(png)?.contentType, 'image/png');
    expect(photoUpload(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]))?.contentType, 'image/jpeg');
    expect(photoUpload(Uint8List.fromList(utf8.encode('nije slika'))), isNull);
  });

  testWidgets('odbijena slika ostavlja poruku servera ispod dugmeta', (tester) async {
    final fake = FakeApi({
      'PUT /me/photo': (_) => json(400, {
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'image': ['Slika je prevelika.'],
        },
      }),
    });
    await open(tester, fake, picker: FakePhotoPicker(png));

    await tapCamera(tester);
    await tapText(tester, 'Izaberi iz galerije');

    expect(find.descendant(of: find.byType(FormErrorText), matching: find.text('Slika je prevelika.')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('kad se profil ne učita, odjava je u zaglavlju', (tester) async {
    final fake = FakeApi({
      'GET /me': (_) => json(503, {'message': 'Servis nije dostupan.'}),
      'POST /auth/logout': (_) => json(200, {}),
    });
    await open(tester, fake);

    await tester.tap(find.byTooltip('Odjava'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/auth/logout'), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Odjavi se'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/auth/logout'), hasLength(1));
  });

  testWidgets('uklanjanje slike traži potvrdu', (tester) async {
    final fake = FakeApi({
      'GET /me': (_) => json(200, profileJson(photoKey: 'k1')),
      'DELETE /me/photo': (_) => json(200, profileJson()),
    });
    await open(tester, fake);

    await tapCamera(tester);
    await tapText(tester, 'Ukloni sliku');
    expect(fake.sent('DELETE', '/me/photo'), isEmpty);
    await tapText(tester, 'Ukloni');

    expect(fake.sent('DELETE', '/me/photo'), hasLength(1));
  });

  testWidgets('avatar na Početnoj otvara profil, a odjava je na profilu', (tester) async {
    final fake = FakeApi({
      'GET /dashboard': (_) => json(200, dashboardJson()),
      'POST /auth/logout': (_) => json(200, {}),
    });
    await pumpAt(tester, fake, '/dashboard');

    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Odjavi se');
    expect(fake.sent('POST', '/auth/logout'), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Odjavi se'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/auth/logout'), hasLength(1));
  });
}

typedef ProviderContainerRef = ({String? Function() token});
