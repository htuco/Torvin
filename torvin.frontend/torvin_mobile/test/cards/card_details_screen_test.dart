import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_mobile/features/transactions/presentation/transactions_screen.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/cards/presentation/card_actions.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

void main() {
  // Moja druga aktivna kartica, cilj prebacivanja balansa izgubljene ili ukradene kartice
  final plata = cardJson(id: 8, name: 'Plata', last4: '2222', balance: 30, isDefault: false);

  FakeApi api(
    Map<String, dynamic> card, {
    List<Map<String, dynamic>>? targets,
    bool moveFails = false,
    bool cancelFails = false,
    int openPerStatus = 1,
  }) =>
      FakeApi({
        'GET /cards/7': (_) => json(200, card),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        // Brojanje otvorenih kartica traži stranicu od jednog reda i čita samo `totalCount`
        'GET /cards': (request) => request.url.queryParameters['pageSize'] == '1'
            ? json(200, {...page([]), 'totalCount': openPerStatus})
            : json(200, page(targets ?? [plata])),
        'POST /cards/7/move-balance': (_) => moveFails
            ? json(400, {
                'message': 'Podaci nisu ispravni.',
                'errors': {
                  'toCardId': ['Kartica •••• 2222 nije aktivna.'],
                },
              })
            : json(201, transactionJson(typeCode: 'OwnCardTransfer', typeName: 'Prenos između mojih kartica')),
        'GET /cards/7/movements': (_) => json(200, page([movementJson(transactionJson())])),
        'GET /transactions': (request) => json(200, page([
              if (request.url.queryParameters['direction'] != 'Received') transactionJson(),
            ])),
        'POST /cards/7/block': (_) => json(200, cardJson(status: 'Blocked', statusName: 'Blokirana')),
        'POST /cards/7/cancel': (_) => cancelFails
            ? json(400, {'message': 'Kartica je u međuvremenu promijenjena. Osvježite podatke i pokušajte ponovo.'})
            : json(200, cardJson(status: 'Closed', statusName: 'Zatvorena')),
        'GET /transactions/1': (_) => json(200, transactionJson()),
        'GET /favorite-recipients': (_) => json(200, page([])),
      });

  /// Pločica je onemogućena kad njen `InkWell` nema `onTap`.
  bool tileEnabled(WidgetTester tester, String label) =>
      tester.widget<InkWell>(find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first).onTap != null;

  testWidgets('ukradena kartica: sve akcije su onemogućene, uz razlog', (tester) async {
    final fake = api(cardJson(status: 'Stolen', statusName: 'Ukradena'));
    await pumpAt(tester, fake, '/cards/7');

    expect(tileEnabled(tester, 'Blokiraj'), isFalse);
    expect(tileEnabled(tester, 'Prijavi gubitak'), isFalse);
    expect(tileEnabled(tester, 'QR za primanje'), isFalse);
    expect(find.text(stolenReason), findsOneWidget);
    expect(find.text('Deblokiraj'), findsNothing);
    expect(find.text('Aktiviraj karticu'), findsNothing);

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    expect(find.text('Blokirati karticu •••• 4821?'), findsNothing);
    expect(fake.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('aktivna kartica: blokiranje traži potvrdu, a X ne šalje zahtjev', (tester) async {
    final fake = api(cardJson());
    await pumpAt(tester, fake, '/cards/7');

    expect(tileEnabled(tester, 'Blokiraj'), isTrue);
    await tester.scrollUntilVisible(find.text('Marko Petrović'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('−120,00 BAM'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Blokiraj'), -200, scrollable: find.byType(Scrollable).first);

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    expect(find.text('Blokirati karticu •••• 4821?'), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/cards/7/block'), isEmpty);

    await tester.tap(find.text('Blokiraj'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Blokiraj'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/cards/7/block'), hasLength(1));
    expect(find.text('Kartica •••• 4821 je blokirana.'), findsOneWidget);
  });

  testWidgets('kartica na čekanju: otkazivanje uz potvrdu, pa poruka i povratak na listu', (tester) async {
    final fake = api(cardJson(status: 'Pending', statusName: 'Na čekanju'));
    await pumpAt(tester, fake, '/cards/7');

    // Tekstualno dugme 44, 8 ispod "Aktiviraj karticu" (1l)
    final cancel = find.widgetWithText(TextButton, 'Otkaži dodavanje');
    expect(tester.getSize(cancel).height, AppConstants.secondaryActionHeight);
    expect(tester.getTopLeft(cancel).dy,
        tester.getBottomLeft(find.widgetWithText(FilledButton, 'Aktiviraj karticu')).dy + AppConstants.spacingSM);

    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.text('Otkazati dodavanje kartice •••• 4821?'), findsOneWidget);
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/cards/7/cancel'), isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Otkaži dodavanje'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Otkaži dodavanje'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/cards/7/cancel'), hasLength(1));
    expect(find.text('Dodavanje kartice •••• 4821 je otkazano.'), findsOneWidget);
    // Detalji su zatvoreni: nema ni otkazivanja ni aktivacije, a lista kartica je ispod
    expect(find.text('Otkaži dodavanje'), findsNothing);
    expect(find.text('Aktiviraj karticu'), findsNothing);
  });

  testWidgets('otkazivanje koje server odbije: poruka servera, a detalji ostaju', (tester) async {
    final fake = api(cardJson(status: 'Pending', statusName: 'Na čekanju'), cancelFails: true);
    await pumpAt(tester, fake, '/cards/7');

    await tester.tap(find.widgetWithText(TextButton, 'Otkaži dodavanje'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Otkaži dodavanje'));
    await tester.pumpAndSettle();

    expect(find.text('Kartica je u međuvremenu promijenjena. Osvježite podatke i pokušajte ponovo.'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Otkaži dodavanje'), findsOneWidget);
  });

  testWidgets('aktivna kartica nema otkazivanje dodavanja', (tester) async {
    await pumpAt(tester, api(cardJson()), '/cards/7');

    expect(find.text('Otkaži dodavanje'), findsNothing);
  });

  testWidgets('kartica koju je blokirao administrator: Deblokiraj i Prijavi su onemogućeni, uz razlog', (tester) async {
    final fake = api(cardJson(status: 'Blocked', statusName: 'Blokirana', blockedByAdmin: true));
    await pumpAt(tester, fake, '/cards/7');

    expect(tileEnabled(tester, 'Deblokiraj'), isFalse);
    expect(tileEnabled(tester, 'Prijavi gubitak'), isFalse);
    expect(find.text(blockedByAdminReason), findsOneWidget);

    await tester.tap(find.text('Deblokiraj'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/cards/7/unblock'), isEmpty);
  });

  testWidgets('pokazuje zadnje 3 transakcije te kartice, a "Sve" otvara historiju filtriranu po njoj', (tester) async {
    final fake = api(cardJson());
    await pumpAt(tester, fake, '/cards/7');

    expect(fake.sent('GET', '/cards/7/movements').single.url.queryParameters, {'page': '1', 'pageSize': '3'});
    await tester.scrollUntilVisible(find.text('Sve'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Sve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sve'));
    await tester.pumpAndSettle();

    expect(find.byType(TransactionsScreen), findsOneWidget);
    expect(fake.sent('GET', '/transactions').last.url.queryParameters['cardId'], '7');
  });

  Future<void> showSwitch(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.byType(Switch), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byType(Switch));
    await tester.pumpAndSettle();
  }

  testWidgets('prekidač "Primarna za primanje" šalje zahtjev i javlja uspjeh', (tester) async {
    final fake = FakeApi({
      'GET /cards/7': (_) => json(200, cardJson(isDefault: false)),
      'GET /cards/7/movements': (_) => json(200, page([])),
      'POST /cards/7/default': (_) => json(200, cardJson()),
    });
    await pumpAt(tester, fake, '/cards/7');
    await showSwitch(tester);
    expect(find.text('Uplate u BAM idu na ovu karticu'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/cards/7/default'), hasLength(1));
    expect(find.textContaining('je sada primarna za primanje'), findsOneWidget);
  });

  testWidgets('na primarnoj kartici je prekidač uključen, a dodir ga ne gasi i ne šalje zahtjev', (tester) async {
    final fake = api(cardJson());
    await pumpAt(tester, fake, '/cards/7');
    await showSwitch(tester);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(fake.sent('POST', '/cards/7/default'), isEmpty);
  });

  testWidgets('prijava bez izabranog razloga ne zatvara dijalog ni ne šalje zahtjev', (tester) async {
    final fake = api(cardJson());
    await pumpAt(tester, fake, '/cards/7');

    await tester.tap(find.text('Prijavi gubitak'));
    await tester.pumpAndSettle();
    expect(find.text('Prijaviti karticu •••• 4821?'), findsOneWidget);
    expect(find.text('Ako ste je samo zagubili, možete je privremeno blokirati.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Prijavi'));
    await tester.pumpAndSettle();
    expect(find.text('Razlog prijave je obavezan.'), findsOneWidget);
    expect(fake.sent('POST', '/cards/7/report'), isEmpty);
  });

  testWidgets('dodir na red historije otvara detalje transakcije', (tester) async {
    await pumpAt(tester, api(cardJson()), '/cards/7');
    await tester.scrollUntilVisible(find.text('Marko Petrović'), 200, scrollable: find.byType(Scrollable).first);
    // Red može ostati ispod docka, pa se prvo doskrola na vrh
    await tester.ensureVisible(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Detalji transakcije'), findsOneWidget);
    expect(find.text('TRV-261120-0001'), findsOneWidget);
  });

  testWidgets('onemogućena pločica ima sivu ikonu kao brze akcije, a labela je 13/16', (tester) async {
    await pumpAt(tester, api(cardJson(status: 'Stolen', statusName: 'Ukradena')), '/cards/7');
    await tester.scrollUntilVisible(find.text('QR za primanje'), 200, scrollable: find.byType(Scrollable).first);

    final icon = tester.widget<Icon>(find.byIcon(LucideIcons.qrCode));
    expect(icon.color, TorvinColors.light.subdued);
    final label = tester.widget<Text>(find.text('QR za primanje')).style!;
    expect((label.fontSize, label.fontSize! * label.height!, label.fontWeight), (13, 16, FontWeight.w500));
  });

  testWidgets('prazna historija kartice ima tekst iz DS-a i ikonu inbox', (tester) async {
    final fake = FakeApi({
      'GET /cards/7': (_) => json(200, cardJson()),
      'GET /cards/7/movements': (_) => json(200, page([])),
    });
    await pumpAt(tester, fake, '/cards/7');
    await tester.scrollUntilVisible(find.text('Kada pošaljete ili primite novac, pojaviće se ovdje.'), 200);

    expect(find.byIcon(LucideIcons.inbox), findsOneWidget);
  });

  testWidgets('štednja je u historiji kartice: smjer iz pogleda kartice, dodir otvara cilj, a obrisan cilj ne', (tester) async {
    final fake = api(cardJson());
    fake.routes['GET /cards/7/movements'] = (_) => json(200, page([
      savingsMovementJson(goalId: 4, goalName: 'Auto', type: 'Withdrawal', amount: 30),
      savingsMovementJson(goalId: null, goalName: 'Ljetovanje', type: 'Deposit', amount: 40),
      movementJson(transactionJson()),
    ]));
    await pumpAt(tester, fake, '/cards/7');
    await tester.scrollUntilVisible(find.text('Marko Petrović'), 200, scrollable: find.byType(Scrollable).first);

    expect(find.text('+30,00 BAM'), findsOneWidget);
    expect(find.text('−40,00 BAM'), findsOneWidget);
    expect(find.byIcon(LucideIcons.piggyBank), findsNWidgets(2));

    await tester.ensureVisible(find.text('Štednja: Ljetovanje'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Štednja: Ljetovanje'));
    await tester.pumpAndSettle();
    expect(find.text('Štednja: Ljetovanje'), findsOneWidget);

    await tester.tap(find.text('Štednja: Auto'));
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/savings-goals/4'), hasLength(1));
  });

  testWidgets('cilj obrisan s ekrana otvorenog iz historije kartice poslije povratka nema dodir', (tester) async {
    var deleted = false;
    final fake = api(cardJson());
    fake.routes.addAll({
      'GET /cards/7/movements': (_) => json(200, page([
        savingsMovementJson(goalId: deleted ? null : 3, goalName: 'Auto', type: 'Withdrawal', amount: 30),
      ])),
      'GET /savings-goals/3': (_) => json(200, savingsGoalJson(saved: 0, percent: 0)),
      'GET /savings-goals/3/movements': (_) => json(200, page([])),
      'DELETE /savings-goals/3': (_) {
        deleted = true;
        return http.Response('', 204);
      },
    });
    await pumpAt(tester, fake, '/cards/7');
    final row = find.text('Štednja: Auto');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Obriši cilj'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Obriši cilj'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(TorvinDialog), matching: find.text('Obriši cilj')));
    await tester.pumpAndSettle();

    expect(fake.sent('GET', '/cards/7/movements'), hasLength(2));
    expect(tester.widget<InkWell>(find.ancestor(of: row, matching: find.byType(InkWell)).first).onTap, isNull);
  });

  Finder moveButton() => find.widgetWithText(FilledButton, 'Prebaci balans');

  testWidgets('izgubljena kartica s balansom: izbor kartice i potvrda, pa POST i poruka uspjeha', (tester) async {
    final fake = api(cardJson(status: 'Lost', statusName: 'Izgubljena'));
    await pumpAt(tester, fake, '/cards/7');

    expect(tester.widget<FilledButton>(moveButton()).onPressed, isNotNull);
    await tester.tap(moveButton());
    await tester.pumpAndSettle();
    expect(find.text('Prebaciti 1.245,00 BAM?'), findsOneWidget);
    expect(find.text('Plata •••• 2222'), findsOneWidget);
    expect(find.text('Dostupno 30,00 BAM'), findsOneWidget);

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    expect(fake.sent('POST', '/cards/7/move-balance'), isEmpty);

    await tester.tap(moveButton());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Prebaci'));
    await tester.pumpAndSettle();

    expect(jsonDecode(fake.sent('POST', '/cards/7/move-balance').single.body), {'toCardId': 8});
    expect(find.text('Prebačeno 1.245,00 BAM na karticu •••• 2222.'), findsOneWidget);
    // Kartica se ponovo učita, da pokaže balans 0
    expect(fake.sent('GET', '/cards/7'), hasLength(2));
  });

  testWidgets('istekla kartica je siva s oznakom, uz razlog, a balans se može prebaciti', (tester) async {
    await pumpAt(tester, api(cardJson(status: 'Expired', statusName: 'Istekla')), '/cards/7');

    expect(find.text(expiredReason), findsOneWidget);
    expect(tileEnabled(tester, 'QR za primanje'), isFalse);
    expect(tester.widget<FilledButton>(moveButton()).onPressed, isNotNull);
    expect(tester.widget<TorvinCard>(find.byType(TorvinCard)).blockedLabel, 'Istekla');
    expect(find.textContaining('Bila je primarna, ali je istekla.'), findsOneWidget);
  });

  testWidgets('bez moje aktivne kartice iste valute: dugme je onemogućeno, uz razlog i put do nove kartice',
      (tester) async {
    final euro = cardJson(id: 8, name: 'Putovanja', last4: '2222', currency: 'EUR', isDefault: false);
    await pumpAt(tester, api(cardJson(status: 'Stolen', statusName: 'Ukradena'), targets: [euro]), '/cards/7');

    expect(tester.widget<FilledButton>(moveButton()).onPressed, isNull);
    expect(find.text(moveBalanceNeedsCardReason('BAM')), findsOneWidget);

    await tester.tap(find.text('Dodaj karticu'));
    await tester.pumpAndSettle();
    expect(find.text('Nova kartica'), findsOneWidget);
  });

  testWidgets('izgubljena kartica bez balansa nema prebacivanje', (tester) async {
    final fake = api(cardJson(status: 'Lost', statusName: 'Izgubljena', balance: 0));
    await pumpAt(tester, fake, '/cards/7');

    expect(moveButton(), findsNothing);
    // Ciljne kartice (moje aktivne, prva stranica) se tada ni ne traže
    final activeCards = fake.sent('GET', '/cards').where(
        (r) => r.url.queryParameters['page'] == '1' && r.url.queryParameters['cardStatusId'] == '2');
    expect(activeCards, isEmpty);
  });

  testWidgets('greška servera za ciljnu karticu se javlja porukom polja', (tester) async {
    await pumpAt(tester, api(cardJson(status: 'Lost', statusName: 'Izgubljena'), moveFails: true), '/cards/7');

    await tester.tap(moveButton());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Prebaci'));
    await tester.pumpAndSettle();

    expect(find.text('Kartica •••• 2222 nije aktivna.'), findsOneWidget);
  });

  Finder transferButton() => find.widgetWithText(OutlinedButton, 'Prebaci na drugu karticu');

  Future<void> openTransfer(WidgetTester tester, FakeApi fake) async {
    await pumpAt(tester, fake, '/cards/7');
    await tester.ensureVisible(transferButton());
    await tester.pumpAndSettle();
    await tester.tap(transferButton());
    await tester.pumpAndSettle();
  }

  final transferAmount = find.descendant(of: find.byType(AmountField), matching: find.byType(TextField));

  testWidgets('aktivna kartica: iznos na drugu karticu, bez same sebe u izboru', (tester) async {
    final fake = api(cardJson(), targets: [cardJson(), plata]);
    await openTransfer(tester, fake);
    final dialog = find.byType(TorvinDialog);
    expect(find.descendant(of: dialog, matching: find.byType(RadioListTile<int>)), findsOneWidget);

    await tester.enterText(transferAmount, '5.000,00');
    await tester.tap(find.widgetWithText(FilledButton, 'Prebaci'));
    await tester.pumpAndSettle();
    expect(find.text(Validators.insufficientFundsMessage('4821')), findsOneWidget);
    expect(fake.sent('POST', '/cards/7/move-balance'), isEmpty);

    await tester.enterText(transferAmount, '45,50');
    await tester.tap(find.widgetWithText(FilledButton, 'Prebaci'));
    await tester.pumpAndSettle();
    expect(jsonDecode(fake.sent('POST', '/cards/7/move-balance').single.body), {'toCardId': 8, 'amount': 45.5});
    expect(dialog, findsNothing);
    expect(find.text('Prebačeno 45,50 BAM na karticu •••• 2222.'), findsOneWidget);
    expect(fake.sent('GET', '/cards/7'), hasLength(2));
  });

  testWidgets('greška servera za drugu karticu stoji u dijalogu', (tester) async {
    await openTransfer(tester, api(cardJson(), moveFails: true));
    await tester.enterText(transferAmount, '10');
    await tester.tap(find.widgetWithText(FilledButton, 'Prebaci'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(TorvinDialog), matching: find.text('Kartica •••• 2222 nije aktivna.')),
      findsOneWidget,
    );
  });

  testWidgets('kartice za prebacivanje koje se ne učitaju imaju ponovni pokušaj, i kad je pao šifarnik', (tester) async {
    final fake = api(cardJson());
    final statuses = fake.routes['GET /card-statuses']!;
    fake.routes['GET /card-statuses'] = (_) => json(503, {'message': 'Servis nije dostupan.'});
    await pumpAt(tester, fake, '/cards/7');
    expect(tester.widget<OutlinedButton>(transferButton()).onPressed, isNull);
    expect(find.text('Kartice za prebacivanje se nisu učitale. Servis nije dostupan.'), findsOneWidget);

    fake.routes['GET /card-statuses'] = statuses;
    await tester.ensureVisible(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(transferButton()).onPressed, isNotNull);
    expect(find.textContaining('nisu učitale'), findsNothing);
  });

  testWidgets('bez druge aktivne kartice iste valute prebacivanje je onemogućeno uz razlog', (tester) async {
    final euro = cardJson(id: 8, name: 'Putovanja', last4: '2222', currency: 'EUR', isDefault: false);
    await pumpAt(tester, api(cardJson(), targets: [cardJson(), euro]), '/cards/7');

    expect(tester.widget<OutlinedButton>(transferButton()).onPressed, isNull);
    expect(find.text(moveBalanceNeedsCardReason('BAM')), findsOneWidget);
  });

  testWidgets('bez ciljne kartice i s 5 otvorenih kartica: "Dodaj karticu" je onemogućeno uz razlog', (tester) async {
    final euro = cardJson(id: 8, name: 'Putovanja', last4: '2222', currency: 'EUR', isDefault: false);
    // Po statusu (na čekanju, aktivna, blokirana) 2 kartice, ukupno 6
    final fake = api(cardJson(status: 'Lost', statusName: 'Izgubljena'), targets: [euro], openPerStatus: 2);
    await pumpAt(tester, fake, '/cards/7');

    final addCard = tester.widget<TextButton>(
      find.ancestor(of: find.text('Dodaj karticu'), matching: find.byType(TextButton)),
    );
    expect(addCard.onPressed, isNull);
    expect(find.text(tooManyCardsMessage), findsOneWidget);
  });
}
