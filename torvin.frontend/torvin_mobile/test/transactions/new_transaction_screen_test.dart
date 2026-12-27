import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/amount_field.dart';
import 'package:torvin_mobile/app/widgets/initials_avatar.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/recipients/data/recipient_providers.dart';

import '../support/fake_api.dart';

void main() {
  const insufficient = 'Nedovoljno sredstava na kartici •••• 4821.';

  FakeApi api({
    List<Map<String, dynamic>>? activeCards,
    int searchStatus = 200,
    Object? searchBody,
    int favoritesStatus = 200,
    int createStatus = 201,
    Object? createBody,
    String expectedCode = 'torvin:v1:dobar',
    int? openPerStatus,
  }) =>
      FakeApi({
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        // Brojanje otvorenih kartica traži stranicu od jednog reda i čita samo `totalCount`
        'GET /cards': (request) => openPerStatus != null && request.url.queryParameters['pageSize'] == '1'
            ? json(200, {...page([]), 'totalCount': openPerStatus})
            : json(200, page(activeCards ?? [cardJson()])),
        'GET /favorite-recipients': (_) => favoritesStatus == 200
            ? json(200, page([favoriteJson()]))
            : json(favoritesStatus, {'message': 'Došlo je do greške. Pokušajte ponovo.'}),
        'GET /recipients/search': (_) => json(searchStatus, searchBody ?? page([recipientJson()])),
        'POST /transactions': (_) => json(createStatus, createBody ?? transactionJson()),
        'GET /dashboard': (_) => json(200, dashboardJson()),
        'POST /recipients/resolve-code': (request) {
          final code = (jsonDecode(request.body) as Map<String, dynamic>)['code'];
          return code == expectedCode
              ? json(200, {
                  'userId': 6,
                  'firstName': 'Selma',
                  'lastName': 'Hadžić',
                  'username': 'selma',
                  'network': 'Visa',
                  'last4Digits': '9876',
                  'currencyCode': 'BAM',
                  'amount': 50.0,
                })
              : json(400, {
                  'message': 'Neispravni podaci.',
                  'errors': {
                    'code': ['QR kod je istekao. Zatražite novi od primaoca.'],
                  },
                });
        },
      });

  // Iznos je kartica iznosa (1k), a ostala polja `TorvinTextField`
  Finder field(String label) =>
      label == 'Iznos' ? find.byType(AmountCardField) : find.widgetWithText(TorvinTextField, label);

  String fieldText(WidgetTester tester, String label) =>
      tester.widget<TextField>(find.descendant(of: field(label), matching: find.byType(TextField))).controller!.text;

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> chooseMarko(WidgetTester tester) async {
    await tester.enterText(field('Primalac'), 'mar');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
  }

  testWidgets('iznos: nula, tri decimale i više od balansa padaju bez zahtjeva, a minus se ne može ukucati',
      (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/new');
    await chooseMarko(tester);

    await tester.enterText(field('Iznos'), '0');
    await tapButton(tester, 'Nastavi');
    expect(find.text(Validators.amountMessage), findsOneWidget);

    await tester.enterText(field('Iznos'), '1,234');
    await tester.pumpAndSettle();
    expect(find.text(Validators.amountMessage), findsOneWidget);

    await tester.enterText(field('Iznos'), '1.500,00');
    await tester.pumpAndSettle();
    expect(find.text(insufficient), findsOneWidget);

    await tester.enterText(field('Iznos'), '-5');
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'Iznos'), '5');

    await tapButton(tester, 'Nastavi');
    await tapButton(tester, 'Uredi');
    expect(fake.sent('POST', '/transactions'), isEmpty);
  });

  testWidgets('primalac iz pretrage, potvrda u dijalogu i slanje s mojom karticom', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/transactions/new');

    expect(find.text('Dostupno 1.245,00 BAM'), findsOneWidget);
    await tapButton(tester, 'Nastavi');
    expect(find.text('Izaberite primaoca iz rezultata, omiljenih ili QR koda.'), findsOneWidget);
    expect(find.text('Iznos je obavezan.'), findsOneWidget);

    await chooseMarko(tester);
    expect(fake.sent('GET', '/recipients/search').single.url.queryParameters['fts'], 'mar');
    expect(find.byTooltip('Promijeni primaoca'), findsOneWidget);

    await tester.tap(find.text('50'));
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'Iznos'), '50,00');
    await tester.enterText(field('Iznos'), '120');
    await tester.enterText(field('Napomena (opciono)'), 'Večera');

    await tapButton(tester, 'Nastavi');
    expect(find.text('Poslati 120,00 BAM?'), findsOneWidget);
    expect(find.text('Marko Petrović (@marko.p)'), findsOneWidget);
    await tapButton(tester, 'Uredi');
    expect(fake.sent('POST', '/transactions'), isEmpty);

    await tapButton(tester, 'Nastavi');
    await tester.tap(find.widgetWithText(FilledButton, 'Potvrdi i pošalji'));
    await tester.pumpAndSettle();

    final body = jsonDecode(fake.sent('POST', '/transactions').single.body) as Map<String, dynamic>;
    expect(body, {'fromCardId': 7, 'toUserId': 5, 'amount': 120, 'note': 'Večera'});
    expect(find.text('Poslali ste 120,00 BAM'), findsOneWidget);
    expect(find.text('Primalac: Marko Petrović'), findsOneWidget);
    expect(find.text('TRV-261120-0001'), findsOneWidget);
    // Početna je učitana pri startu. Tab koji se ne vidi pauzira svoje providere (Riverpod 3), pa se osvježen balans
    // traži kad se Početna ponovo prikaže
    await tester.tap(find.text('Na početnu'));
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/dashboard'), hasLength(2));
  });

  testWidgets('greška iznosa sa servera stoji ispod polja, a forma ostaje', (tester) async {
    final fake = api(createStatus: 400, createBody: {
      'message': 'Neispravni podaci.',
      'errors': {
        'amount': [insufficient],
      },
    });
    await pumpAt(tester, fake, '/transactions/new');
    await chooseMarko(tester);
    await tester.enterText(field('Iznos'), '100');

    await tapButton(tester, 'Nastavi');
    await tester.tap(find.widgetWithText(FilledButton, 'Potvrdi i pošalji'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/transactions'), hasLength(1));
    expect(find.text(insufficient), findsOneWidget);
    expect(find.text('Nastavi'), findsOneWidget);
  });

  testWidgets('QR: istekao kod javlja grešku ispod primaoca, a ispravan popuni primaoca i iznos', (tester) async {
    var scanned = 'torvin:v1:istekao';
    final fake = api();
    await pumpAt(
      tester,
      fake,
      '/transactions/new',
      overrides: [scanCodeProvider.overrideWithValue((_) async => scanned)],
    );

    await tester.tap(find.byTooltip('Skeniraj QR kod'));
    await tester.pumpAndSettle();
    expect(find.text('QR kod je istekao. Zatražite novi od primaoca.'), findsOneWidget);

    scanned = 'torvin:v1:dobar';
    await tester.tap(find.byTooltip('Skeniraj QR kod'));
    await tester.pumpAndSettle();
    expect(find.text('QR kod je istekao. Zatražite novi od primaoca.'), findsNothing);
    expect(find.text('Selma Hadžić'), findsOneWidget);
    expect(find.text('@selma · Visa •••• 9876'), findsOneWidget);
    expect(fieldText(tester, 'Iznos'), '50,00');
  });

  testWidgets('omiljeni iz reda se biraju jednim dodirom, s nadimkom ispod imena', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');

    await tester.tap(find.text('Cimerka'));
    await tester.pumpAndSettle();
    expect(find.text('Selma Hadžić'), findsOneWidget);
    expect(find.text('@selma · Cimerka'), findsOneWidget);
    expect(find.byTooltip('Promijeni primaoca'), findsOneWidget);
  });

  testWidgets('greška pretrage s backenda stoji ispod polja s porukom polja', (tester) async {
    const tooLong = 'Pretraga može imati najviše 100 znakova.';
    await pumpAt(
      tester,
      api(searchStatus: 400, searchBody: {
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'fts': [tooLong],
        },
      }),
      '/transactions/new',
    );

    await tester.enterText(field('Primalac'), 'marko');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text(tooLong), findsOneWidget);
    expect(find.text('Podaci nisu ispravni.'), findsNothing);
  });

  testWidgets('pretraga prima najviše 100 znakova, kako piše ispod polja', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');

    expect(find.text('Unesite od 3 do 100 znakova.'), findsOneWidget);
    await tester.enterText(field('Primalac'), 'a' * 150);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'Primalac'), hasLength(100));
  });

  testWidgets('omiljeni koji se nisu učitali ne ruše formu, a ispod piše zašto', (tester) async {
    await pumpAt(tester, api(favoritesStatus: 500), '/transactions/new');

    expect(find.text('Omiljeni primaoci se nisu učitali. Došlo je do greške. Pokušajte ponovo.'), findsOneWidget);
    await chooseMarko(tester);
    expect(find.byTooltip('Promijeni primaoca'), findsOneWidget);
  });

  testWidgets('bez aktivne kartice forma se ne otvara, a nudi se dodavanje kartice', (tester) async {
    await pumpAt(tester, api(activeCards: []), '/transactions/new');

    expect(find.text('Za slanje je potrebna kartica'), findsOneWidget);
    expect(find.text('Dodaj virtuelnu karticu'), findsOneWidget);
    expect(find.text('Nastavi'), findsNothing);
  });

  testWidgets('bez kartice: stanje preko ekrana s ikonom slanja i plusom u dugmetu (1n)', (tester) async {
    await pumpAt(tester, api(activeCards: []), '/transactions/new');

    expect(find.byIcon(LucideIcons.send), findsOneWidget);
    expect(find.descendant(of: find.byType(FilledButton), matching: find.byIcon(LucideIcons.plus)), findsOneWidget);
  });

  testWidgets('bez aktivne kartice i s 5 otvorenih kartica: dodavanje je onemogućeno uz razlog', (tester) async {
    // Po statusu (na čekanju, aktivna, blokirana) 2 kartice, ukupno 6
    await pumpAt(tester, api(activeCards: [], openPerStatus: 2), '/transactions/new');

    final add = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Dodaj virtuelnu karticu'), matching: find.byType(FilledButton)),
    );
    expect(add.onPressed, isNull);
    expect(find.text(tooManyCardsMessage), findsOneWidget);
  });

  testWidgets('dok se kartice učitavaju, forma je skeleton, a ne spinner', (tester) async {
    await pumpAt(tester, FakeApi(api().routes, delay: const Duration(milliseconds: 100)), '/transactions/new',
        settle: false);

    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Nastavi'), findsOneWidget);
  });

  testWidgets('birač kartice: meni mijenja karticu i "Dostupno", a slanje ide s izabrane', (tester) async {
    final fake = api(activeCards: [
      cardJson(),
      cardJson(id: 8, name: 'Putna', last4: '5555', balance: 300, isDefault: false),
    ]);
    await pumpAt(tester, fake, '/transactions/new');
    expect(find.text('Glavna •••• 4821'), findsOneWidget);
    expect(find.text('Dostupno 1.245,00 BAM'), findsOneWidget);

    await tester.tap(find.text('Glavna •••• 4821'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putna •••• 5555'));
    await tester.pumpAndSettle();
    expect(find.text('Dostupno 300,00 BAM'), findsOneWidget);

    await chooseMarko(tester);
    await tester.enterText(field('Iznos'), '20');
    await tapButton(tester, 'Nastavi');
    await tester.tap(find.widgetWithText(FilledButton, 'Potvrdi i pošalji'));
    await tester.pumpAndSettle();
    expect((jsonDecode(fake.sent('POST', '/transactions').single.body) as Map)['fromCardId'], 8);
  });

  testWidgets('QR kod u valuti druge kartice prebaci i prikaz birača na nju', (tester) async {
    await pumpAt(
      tester,
      api(activeCards: [
        cardJson(id: 8, name: 'Putna', last4: '5555', currency: 'EUR', balance: 300),
        cardJson(isDefault: false),
      ]),
      '/transactions/new',
      overrides: [scanCodeProvider.overrideWithValue((_) async => 'torvin:v1:dobar')],
    );
    expect(find.text('Dostupno 300,00 EUR'), findsOneWidget);

    await tester.tap(find.byTooltip('Skeniraj QR kod'));
    await tester.pumpAndSettle();
    expect(find.text('Glavna •••• 4821'), findsOneWidget);
    expect(find.text('Dostupno 1.245,00 BAM'), findsOneWidget);
  });

  testWidgets('greška iznosa: ivica kartice 2 u boji greške, a kartica iste visine', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');
    final card = find.descendant(of: field('Iznos'), matching: find.byType(Container)).first;
    final height = tester.getSize(card).height;

    await tester.enterText(field('Iznos'), '0');
    await tester.pumpAndSettle();
    final decoration = tester.widget<Container>(card).decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    // Kartica s greškom je bez sjene (1m)
    expect(decoration.boxShadow, isNull);
    final scheme = Theme.of(tester.element(card)).colorScheme;
    expect(border.top.width, AppConstants.borderWidthMedium);
    expect(border.top.color, scheme.error);
    expect(tester.getSize(card).height, height);
    expect(find.text(Validators.amountMessage), findsOneWidget);
  });

  testWidgets('kartica iznosa: valuta u pilu i brze sume 32 u kartici', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');

    final quick = find.ancestor(of: find.text('50'), matching: find.byType(ChoiceChip));
    expect(tester.getSize(quick).height, AppConstants.quickAmountHeight);
    expect(find.descendant(of: field('Iznos'), matching: find.byType(ChoiceChip)), findsNWidgets(4));
    final pill = find.ancestor(of: find.text('BAM'), matching: find.byType(Container)).first;
    expect(tester.getSize(pill).height, AppConstants.currencyPillHeight);
  });

  testWidgets('omiljeni bez nadimka ima ime i početno slovo prezimena (1k)', (tester) async {
    await pumpAt(
      tester,
      FakeApi({
        ...api().routes,
        'GET /favorite-recipients': (_) => json(200, page([favoriteJson(nickname: null)])),
      }),
      '/transactions/new',
    );

    expect(find.text('Selma H.'), findsOneWidget);
    expect(find.text('Selma Hadžić'), findsNothing);
  });

  testWidgets('omiljeni ostaju ispod izabranog primaoca, a izabrani omiljeni je označen', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');
    expect(find.text('Omiljeni'), findsNothing);

    await chooseMarko(tester);
    expect(find.text('Cimerka'), findsOneWidget);
    InitialsAvatar selma() => tester.widget<InitialsAvatar>(
          find.descendant(of: find.ancestor(of: find.text('Cimerka'), matching: find.byType(InkWell)),
              matching: find.byType(InitialsAvatar)),
        );
    expect(selma().selected, isFalse);

    await tester.tap(find.text('Cimerka'));
    await tester.pumpAndSettle();
    expect(find.text('@selma · Cimerka'), findsOneWidget);
    expect(selma().selected, isTrue);

    await tester.tap(find.byTooltip('Promijeni primaoca'));
    await tester.pumpAndSettle();
    expect(field('Primalac'), findsOneWidget);
    expect(selma().selected, isFalse);
  });

  testWidgets('"Nastavi" je na dnu ekrana, a na niskom ekranu ispod zadnjeg polja', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');
    final button = find.widgetWithText(FilledButton, 'Nastavi');
    final list = tester.getRect(find.byType(CustomScrollView));
    expect(tester.getRect(button).bottom, list.bottom - AppConstants.spacingMD);

    tester.view.physicalSize = const Size(800, 600);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    final category = tester.getRect(find.byType(TorvinDropdownField<int?>));
    expect(tester.getRect(button).top, category.bottom + AppConstants.spacingMD);
  });

  testWidgets('potvrda: red Datum, savjet i dugmad jedno ispod drugog (1l)', (tester) async {
    await pumpAt(tester, api(), '/transactions/new');
    await chooseMarko(tester);
    await tester.enterText(field('Iznos'), '20');
    await tapButton(tester, 'Nastavi');

    expect(find.text('Datum'), findsOneWidget);
    expect(find.text(DateFormatter.date(DateTime.now())), findsOneWidget);
    expect(find.text('Novac stiže odmah.'), findsOneWidget);
    final confirm = find.widgetWithText(FilledButton, 'Potvrdi i pošalji');
    expect(find.descendant(of: confirm, matching: find.byIcon(LucideIcons.shieldCheck)), findsOneWidget);
    final edit = tester.getRect(find.widgetWithText(TextButton, 'Uredi'));
    expect(edit.top, tester.getRect(confirm).bottom + AppConstants.spacingSM);
    expect(edit.width, tester.getRect(confirm).width);
    expect(edit.height, AppConstants.secondaryActionHeight);
  });
}
