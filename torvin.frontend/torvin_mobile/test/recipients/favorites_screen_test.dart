import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/photo_avatar.dart';

import '../support/fake_api.dart';

void main() {
  const rowTitle = 'Cimerka';
  FakeApi api({List<Map<String, dynamic>>? favorites}) => FakeApi({
        'GET /favorite-recipients': (_) => json(200, page(favorites ?? [favoriteJson()])),
        'PUT /favorite-recipients/3': (request) => json(200, {
              ...favoriteJson(),
              'nickname': (jsonDecode(request.body) as Map<String, dynamic>)['nickname'],
            }),
        'DELETE /favorite-recipients/3': (_) => http.Response('', 204),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page([cardJson()])),
      });

  Future<void> open(WidgetTester tester, FakeApi fake) async {
    await pumpAt(tester, fake, '/favorites');
    await tester.tap(find.text(rowTitle));
    await tester.pumpAndSettle();
  }

  Finder pill(String label) => find.bySemanticsLabel(label);
  final field = find.widgetWithText(TorvinTextField, 'Nadimak (opciono)');

  Future<void> rename(WidgetTester tester, String nickname) async {
    await tester.tap(pill('Nadimak Cimerka, izmijeni'));
    await tester.pumpAndSettle();
    await tester.enterText(field, nickname);
    await tester.tap(find.text('Sačuvaj nadimak'));
    await tester.pumpAndSettle();
  }

  testWidgets('lista pokazuje nadimak, a kontakt kartica osobu i mijenja nadimak bez drugog dijaloga', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/favorites');
    expect(find.text('Cimerka'), findsOneWidget);
    expect(find.text('Selma Hadžić · @selma'), findsOneWidget);

    await tester.tap(find.text(rowTitle));
    await tester.pumpAndSettle();
    expect(find.text('Selma Hadžić'), findsOneWidget);
    expect(find.text('@selma'), findsOneWidget);
    await rename(tester, 'Selma');

    expect(jsonDecode(fake.sent('PUT', '/favorite-recipients/3').single.body), {'nickname': 'Selma'});
    expect(field, findsNothing);
    expect(pill('Nadimak Selma, izmijeni'), findsOneWidget);
    expect(fake.sent('GET', '/favorite-recipients'), hasLength(greaterThan(1)));

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(find.text('Nadimak je sačuvan.'), findsOneWidget);
  });

  testWidgets('slika na kontakt kartici je unutar okvira, lijevo od imena, i ne leti iz liste', (tester) async {
    await open(tester, api());

    final card = find.ancestor(of: find.byType(TorvinCloseButton), matching: find.byType(Material)).last;
    final avatar = find.descendant(of: card, matching: find.byType(PhotoAvatar));
    expect(tester.getSize(avatar), const Size.square(AppConstants.contactAvatarSize));
    expect(tester.getRect(card).contains(tester.getTopLeft(avatar)), isTrue);
    expect(tester.getRect(card).contains(tester.getBottomRight(avatar)), isTrue);
    expect(tester.getTopRight(avatar).dx, lessThan(tester.getTopLeft(find.text('Selma Hadžić')).dx));
    expect(find.byType(Hero), findsNothing);
  });

  testWidgets('dok se nadimak čuva, klik van kartice i Nazad je ne zatvaraju', (tester) async {
    final slow = FakeApi(api().routes, delay: const Duration(seconds: 1));
    await pumpAt(tester, slow, '/favorites', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.text(rowTitle));
    await tester.pumpAndSettle();
    await tester.tap(pill('Nadimak Cimerka, izmijeni'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'Selma');
    await tester.tap(find.text('Sačuvaj nadimak'));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tapAt(const Offset(10, 10));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TorvinCloseButton), findsOneWidget);

    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(pill('Nadimak Selma, izmijeni'), findsOneWidget);
  });

  testWidgets('čitač ekrana može otvoriti izmjenu nadimka', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, api());
    tester.semantics.tap(find.semantics.byLabel('Nadimak Cimerka, izmijeni'));
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    handle.dispose();
  });

  testWidgets('poslije promjene nadimka forma slanja pokazuje novi', (tester) async {
    await open(tester, api());
    await rename(tester, 'Selma');
    await tester.tap(find.text('Pošalji novac'));
    await tester.pumpAndSettle();

    expect(find.text('@selma · Selma'), findsOneWidget);
    expect(find.text('@selma · Cimerka'), findsNothing);
  });

  testWidgets('prazno polje briše nadimak, a kartica tada nudi dodavanje', (tester) async {
    final fake = api();
    await open(tester, fake);
    await rename(tester, '');

    expect(jsonDecode(fake.sent('PUT', '/favorite-recipients/3').single.body), {'nickname': null});
    expect(pill('Dodaj nadimak'), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(find.text('Nadimak je uklonjen.'), findsOneWidget);
  });

  testWidgets('nepromijenjen nadimak se ne šalje', (tester) async {
    final fake = api();
    await open(tester, fake);
    await rename(tester, ' Cimerka ');

    expect(fake.sent('PUT', '/favorite-recipients/3'), isEmpty);
    expect(field, findsNothing);
  });

  testWidgets('greška servera za nadimak stoji ispod polja, a kartica ostaje otvorena', (tester) async {
    final fake = api();
    fake.routes['PUT /favorite-recipients/3'] = (_) => json(400, {
      'message': 'Podaci nisu ispravni.',
      'errors': {
        'nickname': ['Nadimak nije dozvoljen.'],
      },
    });
    await open(tester, fake);
    await rename(tester, 'Selma');

    expect(find.descendant(of: field, matching: find.text('Nadimak nije dozvoljen.')), findsOneWidget);
    expect(find.text('Pošalji novac'), findsNothing);
  });

  testWidgets('dugo ime i nadimak na 360 px, s tastaturom, nemaju overflow i polje ostaje vidljivo', (tester) async {
    final long = {
      ...favoriteJson(nickname: 'Najbolja cimerka iz studentskog doma na svijetu'),
      'firstName': 'Aleksandra-Anastasija',
      'lastName': 'Hadžiselimović-Karađorđević',
    };
    await pumpAt(tester, api(favorites: [long]), '/favorites');
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Najbolja cimerka').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(LucideIcons.pencil));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.showKeyboard(find.descendant(of: field, matching: find.byType(TextField)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.descendant(of: field, matching: find.byType(EditableText))).bottom, lessThan(640 - 280));
  });

  testWidgets('"Zatraži" otvara novi zahtjev s tom osobom', (tester) async {
    final fake = api();
    fake.routes['GET /currencies'] = (_) => json(200, page([
      {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka', 'symbol': 'KM'},
    ]));
    await open(tester, fake);
    await tester.tap(find.text('Zatraži'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Novi zahtjev'), findsOneWidget);
    expect(find.text('@selma · Cimerka'), findsOneWidget);
  });

  testWidgets('uklanjanje traži potvrdu, a X ne šalje zahtjev', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/favorites');

    await tester.tap(find.text(rowTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ukloni iz omiljenih'));
    await tester.pumpAndSettle();
    expect(find.text('Ukloniti iz omiljenih?'), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(fake.sent('DELETE', '/favorite-recipients/3'), isEmpty);

    await tester.tap(find.text(rowTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ukloni iz omiljenih'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ukloni'));
    await tester.pumpAndSettle();
    expect(fake.sent('DELETE', '/favorite-recipients/3'), hasLength(1));
    expect(find.text('Uklonjeno iz omiljenih: Selma Hadžić.'), findsOneWidget);
  });

  testWidgets('dodir na primaoca otvara novu transakciju s njim', (tester) async {
    await pumpAt(tester, api(), '/favorites');

    await tester.tap(find.text('Cimerka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pošalji novac'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nova transakcija'), findsOneWidget);
    expect(find.text('@selma · Cimerka'), findsOneWidget);
    expect(find.byTooltip('Promijeni primaoca'), findsOneWidget);
  });

  testWidgets('bez omiljenih pokazuje kako se dodaju', (tester) async {
    await pumpAt(tester, api(favorites: []), '/favorites');

    expect(find.text('Nemate omiljenih primalaca'), findsOneWidget);
    expect(find.text('Dodajte ga dugmetom + ili iz detalja transakcije.'), findsOneWidget);
  });

  testWidgets('"+" traži korisnika i dodaje ga u omiljene', (tester) async {
    final fake = api(favorites: []);
    fake.routes['GET /recipients/search'] = (_) => json(200, page([
          {'userId': 9, 'firstName': 'Dino', 'lastName': 'Kovač', 'username': 'dino'},
        ]));
    fake.routes['POST /favorite-recipients'] = (_) => json(200, favoriteJson());
    await pumpAt(tester, fake, '/favorites');

    await tester.tap(find.byTooltip('Dodaj primaoca'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'din');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dino Kovač'));
    await tester.pumpAndSettle();

    expect(jsonDecode(fake.sent('POST', '/favorite-recipients').single.body), {'recipientUserId': 9});
    expect(find.text('Dodano u omiljene: Dino Kovač.'), findsOneWidget);
  });
}
