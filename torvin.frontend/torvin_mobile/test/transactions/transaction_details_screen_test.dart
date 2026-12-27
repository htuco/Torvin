import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/initials_avatar.dart';
import 'package:torvin_mobile/app/widgets/photo_avatar.dart';

import '../support/fake_api.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  FakeApi api({
    List<Map<String, dynamic>> favorites = const [],
    int status = 200,
    bool canReceive = true,
    String direction = 'Sent',
    Duration delay = Duration.zero,
  }) =>
      FakeApi(delay: delay, {
        'GET /transactions/1': (_) => status == 200
            ? json(200, transactionJson(note: 'Večera', direction: direction))
            : json(status, {'message': 'Transakcija nije pronađena.'}),
        'GET /favorite-recipients': (_) => json(200, page(favorites)),
        'POST /favorite-recipients': (_) => canReceive
            ? json(201, favoriteJson(userId: 5, nickname: null))
            : json(400, {
                'message': 'Podaci nisu ispravni.',
                'errors': {
                  'recipientUserId': ['Primalac nije pronađen.'],
                },
              }),
      });

  OutlinedButton addButton(WidgetTester tester) => tester.widget<OutlinedButton>(
        find.ancestor(of: find.text('Dodaj u omiljene'), matching: find.byType(OutlinedButton)),
      );

  testWidgets('pokazuje podatke transakcije, a nijedan ID', (tester) async {
    await pumpAt(tester, api(), '/transactions/1');

    // Ime je u zaglavnoj kartici i u redu "Primalac"
    expect(find.text('Marko Petrović'), findsNWidgets(2));
    expect(find.text('−120,00 BAM'), findsOneWidget);
    expect(find.text('Izvršena'), findsOneWidget);
    expect(find.text('Prenos'), findsOneWidget);
    expect(find.text('•••• 4821'), findsOneWidget);
    expect(find.text('•••• 1234'), findsOneWidget);
    expect(find.text('Večera'), findsOneWidget);
    expect(find.text('TRV-261120-0001'), findsOneWidget);
    // ID transakcije (1), kartice (7) i druge strane (5) se ne prikazuju
    final texts = [for (final text in tester.widgetList<Text>(find.byType(Text))) text.data];
    expect(texts, isNot(contains(anyOf('1', '5', '7'))));
  });

  testWidgets('primalac koji je već omiljen: dodavanje je onemogućeno uz razlog', (tester) async {
    final fake = api(favorites: [favoriteJson(userId: 5)]);
    await pumpAt(tester, fake, '/transactions/1');
    await tester.scrollUntilVisible(find.text('Dodaj u omiljene'), 200, scrollable: find.byType(Scrollable).first);

    expect(addButton(tester).onPressed, isNull);
    expect(find.text('Primalac je već među omiljenim.'), findsOneWidget);
    final query = fake.sent('GET', '/favorite-recipients').single.url.queryParameters;
    expect(query['fts'], 'Petrović');
    expect(query['pageSize'], '100');
  });

  testWidgets('dodavanje u omiljene šalje drugu stranu i javlja uspjeh', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/1');
    await tester.ensureVisible(find.text('Dodaj u omiljene'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dodaj u omiljene'));
    await tester.pumpAndSettle();
    expect(jsonDecode(fake.sent('POST', '/favorite-recipients').single.body), {'recipientUserId': 5});
    expect(find.text('Dodano u omiljene: Marko Petrović.'), findsOneWidget);
  });

  testWidgets('primalac koji više ne može primati novac: poruka polja s backenda, ne opšta', (tester) async {
    await pumpAt(tester, api(canReceive: false), '/transactions/1');
    await tester.ensureVisible(find.text('Dodaj u omiljene'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dodaj u omiljene'));
    await tester.pumpAndSettle();
    expect(find.text('Primalac nije pronađen.'), findsOneWidget);
    expect(find.text('Podaci nisu ispravni.'), findsNothing);
  });

  testWidgets('tuđa ili nepostojeća transakcija pokazuje poruku backenda', (tester) async {
    await pumpAt(tester, api(status: 404), '/transactions/1');

    expect(find.text('Transakcija se nije učitala'), findsOneWidget);
    expect(find.text('Transakcija nije pronađena.'), findsOneWidget);
  });

  FakeApi withPhoto() {
    final photo = {...transactionJson(), 'counterpartyPhotoKey': 'marko'};
    return FakeApi({
      'GET /transactions': (_) => json(200, page([
        photo,
        {...photo, 'id': 2, 'transactionCategoryId': 1, 'transactionCategoryName': 'Hrana'},
      ])),
      'GET /transactions/1': (_) => json(200, photo),
      'GET /photos/marko': (_) => http.Response.bytes(_png, 200),
    });
  }

  testWidgets('lista ima sliku druge strane, a transakcija s kategorijom zadržava ikonu', (tester) async {
    await pumpAt(tester, withPhoto(), '/transactions');
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('detalji imaju sliku druge strane u veličini avatara', (tester) async {
    await pumpAt(tester, withPhoto(), '/transactions/1');
    expect(tester.getSize(find.byType(PhotoAvatar)), const Size.square(AppConstants.transactionAvatarSize));
    expect(find.descendant(of: find.byType(PhotoAvatar), matching: find.byType(Image)), findsOneWidget);
  });

  testWidgets('zaglavna kartica i redovi po 1p: avatar 56, iznos 32/40, datum sa zarezom, bez reda Smjer',
      (tester) async {
    await pumpAt(tester, api(), '/transactions/1');

    final avatar = tester.widget<InitialsAvatar>(find.byType(InitialsAvatar));
    expect(avatar.size, AppConstants.transactionAvatarSize);
    expect(avatar.initialsSize, AppConstants.transactionInitialsSize);
    final amount = tester.widget<Text>(find.text('−120,00 BAM'));
    expect(amount.style?.fontSize, 32);
    expect(amount.style!.fontSize! * amount.style!.height!, 40);
    expect(find.text(DateFormatter.dateTimeComma(DateTime.parse('2026-11-20T09:15:00Z'))), findsOneWidget);
    expect(find.text('Sa kartice'), findsOneWidget);
    expect(find.text('Primalac'), findsOneWidget);
    expect(find.text('Kartica primaoca'), findsOneWidget);
    expect(find.text('Smjer'), findsNothing);
    expect(find.text('Poslano'), findsNothing);
  });

  testWidgets('primljena transakcija: "Na karticu" i "Pošiljalac"', (tester) async {
    await pumpAt(tester, api(direction: 'Received'), '/transactions/1');

    expect(find.text('Na karticu'), findsOneWidget);
    expect(find.text('Pošiljalac'), findsOneWidget);
    expect(find.text('Kartica pošiljaoca'), findsOneWidget);
    expect(find.text('Primalac'), findsNothing);
  });

  testWidgets('dok se učitava, ekran je skeleton, a ne spinner', (tester) async {
    await pumpAt(tester, api(delay: const Duration(milliseconds: 100)), '/transactions/1', settle: false);
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // Poslije transakcije se traži i provjera omiljenih, pa se vrijeme pusti za oba zahtjeva
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Dodaj u omiljene'), findsOneWidget);
  });

  testWidgets('greška puni ekran (1j)', (tester) async {
    await pumpAt(tester, api(status: 404), '/transactions/1');
    expect(find.byType(ErrorState), findsOneWidget);
    expect(tester.widget<Text>(find.text('Transakcija se nije učitala')).style?.fontSize,
        AppConstants.screenStateTitleSize);
  });

  testWidgets('prenos između mojih kartica: obje kartice, bez druge strane i bez omiljenih', (tester) async {
    await pumpAt(
      tester,
      FakeApi({
        'GET /transactions/1': (_) =>
            json(200, transactionJson(typeCode: 'OwnCardTransfer', typeName: 'Prenos između mojih kartica')),
      }),
      '/transactions/1',
    );

    // Naziv tipa je u zaglavnoj kartici i u redu "Tip"
    expect(find.text('Prenos između mojih kartica'), findsNWidgets(2));
    expect(find.text('120,00 BAM'), findsOneWidget);
    expect(find.text('Sa kartice'), findsOneWidget);
    expect(find.text('Na karticu'), findsOneWidget);
    expect(find.text('Primalac'), findsNothing);
    expect(find.text('Marko Petrović'), findsNothing);
    expect(find.byType(InitialsAvatar), findsNothing);
    expect(find.text('Dodaj u omiljene'), findsNothing);
  });

  testWidgets('dopuna: priliv s razlogom, bez druge strane i bez omiljenih', (tester) async {
    await pumpAt(
      tester,
      FakeApi({
        'GET /transactions/1': (_) => json(
            200,
            transactionJson(
              direction: 'Received',
              typeCode: 'TopUp',
              typeName: 'Dopuna',
              note: 'Uplata na šalteru',
            )..['counterpartyCardLast4Digits'] = null),
      }),
      '/transactions/1',
    );

    expect(find.text('Dopuna'), findsNWidgets(2));
    expect(find.text('+120,00 BAM'), findsOneWidget);
    expect(find.text('Na karticu'), findsOneWidget);
    expect(find.text('Razlog'), findsOneWidget);
    expect(find.text('Uplata na šalteru'), findsOneWidget);
    expect(find.text('Pošiljalac'), findsNothing);
    expect(find.text('Marko Petrović'), findsNothing);
    expect(find.text('Dodaj u omiljene'), findsNothing);
  });
}
