import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_desktop/shared/image_file.dart';
import 'package:torvin_desktop/shared/user_avatar.dart';

import '../support/fake_api.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _Picker extends ImageFilePicker {
  @override
  Future<ImageFile?> pick() async => ImageFilePicker.read(_png, 'ja.png');
}

class _LockedPicker extends ImageFilePicker {
  @override
  Future<ImageFile?> pick() async => throw const FileSystemException('zaključan');
}

Map<String, dynamic> _transaction(int id, {String type = 'Transfer'}) => {
  'id': id,
  'referenceNumber': 'TRV-$id',
  'amount': 55.0,
  'currencyCode': 'BAM',
  'transactionTypeCode': type,
  'transactionTypeName': type == 'TopUp' ? 'Dopuna' : 'Interni transfer',
  'transactionStatusCode': 'Completed',
  'transactionStatusName': 'Izvršena',
  'senderUserId': 1,
  'senderFirstName': 'Amra',
  'senderLastName': 'Hodžić',
  'senderPhotoKey': 'amra',
  'receiverUserId': 2,
  'receiverFirstName': 'Džemal',
  'receiverLastName': 'Sarić',
  'receiverPhotoKey': null,
  'createdAt': '2026-05-05T10:00:00Z',
};

void main() {
  FakeApi api({String? myPhoto, int removeFailures = 0}) {
    var photo = myPhoto;
    var failures = removeFailures;
    return FakeApi({
      'GET /me': (_) => json(200, {'photoKey': photo}),
      'PUT /me/photo': (_) => json(200, {'photoKey': photo = 'nova'}),
      'DELETE /me/photo': (_) =>
          failures-- > 0 ? json(500, {'message': 'Greška na serveru.'}) : json(200, {'photoKey': photo = null}),
      'GET /admin/audit-logs': (_) => page([
        {
          'id': 1,
          'actorUserFirstName': 'Admin',
          'actorUserLastName': 'Torvin',
          'actorUserPhotoKey': photo,
          'action': 'NewsCreated',
          'entityType': 'News',
          'entityId': 1,
          'createdAt': '2026-05-05T10:00:00Z',
        },
      ]),
      for (final key in ['amra', 'moja', 'nova']) 'GET /photos/$key': (_) => http.Response.bytes(_png, 200),
      'GET /admin/transactions': (_) => page([_transaction(1), _transaction(2), _transaction(3, type: 'TopUp')]),
    });
  }

  testWidgets('ista osoba u više redova učita sliku jednom, bez slike stoje inicijali, a dopuna nema osobu', (
    tester,
  ) async {
    final fake = api();
    await pumpAdminAt(tester, fake, '/transactions', session: adminSession(), size: const Size(1920, 1000));

    expect(fake.sent('GET', '/photos/amra'), hasLength(1));
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('DS'), findsNWidgets(3));
    final topUp = find.ancestor(of: find.text('Administrator').first, matching: find.byType(TransactionPerson));
    expect(find.descendant(of: topUp, matching: find.byType(UserAvatar)), findsNothing);
  });

  testWidgets('u uskoj koloni ime ima prednost i slika se ne crta', (tester) async {
    final fake = api();
    await pumpAdminAt(tester, fake, '/transactions', session: adminSession(), size: const Size(1280, 800));

    expect(find.text('Amra Hodžić'), findsWidgets);
    expect(fake.sent('GET', '/photos/amra'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  group('moja slika', () {
    Future<void> open(
      WidgetTester tester,
      FakeApi fake, {
      String path = '/transactions',
      ImageFilePicker? picker,
    }) async {
      await pumpAdminAt(
        tester,
        fake,
        path,
        session: adminSession(),
        overrides: [imageFilePickerProvider.overrideWithValue(picker ?? _Picker())],
      );
      await tester.tap(find.byTooltip('Korisnički meni'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Moja slika'));
      await tester.pumpAndSettle();
    }

    testWidgets('izbor i slanje, pa je korisnički blok odmah prikaže', (tester) async {
      final fake = api();
      await open(tester, fake);
      await tester.tap(find.text('Sačuvaj sliku'));
      await tester.pumpAndSettle();
      expect(find.text('Izaberite sliku.'), findsOneWidget);
      expect(fake.sent('PUT', '/me/photo'), isEmpty);

      await tester.tap(find.text('Izaberi sliku'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sačuvaj sliku'));
      await tester.pumpAndSettle();

      expect(fake.sent('PUT', '/me/photo'), hasLength(1));
      expect(fake.sent('GET', '/photos/nova'), hasLength(1));
      expect(find.text('Slika je promijenjena.'), findsOneWidget);
      expect(find.byType(TorvinDialog), findsNothing);
    });

    testWidgets('uklanjanje traži potvrdu i vraća inicijale', (tester) async {
      final fake = api(myPhoto: 'moja');
      await open(tester, fake);
      await tester.tap(find.text('Ukloni sliku'));
      await tester.pumpAndSettle();
      expect(fake.sent('DELETE', '/me/photo'), isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'Ukloni sliku'));
      await tester.pumpAndSettle();

      expect(fake.sent('DELETE', '/me/photo'), hasLength(1));
      expect(find.text('Slika je uklonjena.'), findsOneWidget);
      expect(find.text('AT'), findsOneWidget);
    });

    testWidgets('neuspjelo uklanjanje se ponavlja istom akcijom', (tester) async {
      final fake = api(myPhoto: 'moja', removeFailures: 1);
      await open(tester, fake);
      await tester.tap(find.text('Ukloni sliku'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Ukloni sliku'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Slika nije uklonjena.', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();

      expect(fake.sent('DELETE', '/me/photo'), hasLength(2));
      expect(fake.sent('PUT', '/me/photo'), isEmpty);
      expect(find.text('Slika je uklonjena.'), findsOneWidget);
    });

    testWidgets('otvorena lista poslije promjene ima novu sliku', (tester) async {
      final fake = api(myPhoto: 'moja');
      await open(tester, fake, path: '/audit');
      final before = fake.sent('GET', '/admin/audit-logs').length;

      await tester.tap(find.text('Promijeni sliku'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sačuvaj sliku'));
      await tester.pumpAndSettle();

      expect(fake.sent('GET', '/admin/audit-logs'), hasLength(before + 1));
    });

    testWidgets('fajl koji se ne može pročitati javlja grešku', (tester) async {
      await open(tester, api(), picker: _LockedPicker());
      await tester.tap(find.text('Izaberi sliku'));
      await tester.pumpAndSettle();

      expect(find.text('Slika nije učitana. Provjerite da imate pristup fajlu.'), findsOneWidget);
    });
  });
}
