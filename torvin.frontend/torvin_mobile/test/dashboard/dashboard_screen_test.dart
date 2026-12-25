import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/dashboard/presentation/balance_card.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/dashboard/presentation/dashboard_empty_states.dart';
import 'package:torvin_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:torvin_mobile/features/dashboard/presentation/quick_actions.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api(Map<String, dynamic> dashboard) => FakeApi({
        'GET /dashboard': (_) => json(200, dashboard),
        'GET /money-requests': (_) => json(200, {...page([]), 'totalCount': 2}),
        'GET /standing-orders': (_) => json(200, {...page([]), 'totalCount': 3}),
      });

  Map<String, dynamic> eurCard() =>
      {
        ...cardJson(id: 8, name: 'Putovanja', last4: '0937'),
        'currencyCode': 'EUR',
        'balance': 400.0,
        'isDefault': false,
      };

  /// Pločica brze akcije je onemogućena kad njen `InkWell` nema `onTap`.
  bool actionEnabled(WidgetTester tester, String label) =>
      tester.widget<InkWell>(find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first).onTap != null;

  for (final (balances, count) in [
    ([balanceJson('BAM', 1980.26)], '1 kartica'),
    ([balanceJson('BAM', 1980.26), balanceJson('EUR', 393.5), balanceJson('USD', 12)], '3 kartice'),
  ]) {
    testWidgets('kartica balansa je popunjena po visini, dole desno je "$count"', (tester) async {
      // Pravi font, jer je testni puno širi od Intera, pa bi se sadržaj smanjio
      final inter = FontLoader(AppTheme.fontFamily);
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final bytes = File('../torvin_core/assets/fonts/Inter-$weight.ttf').readAsBytesSync();
        inter.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await inter.load();
      final cards = [for (var i = 0; i < balances.length; i++) cardJson(id: 7 + i)];
      await pumpAt(
        tester,
        FakeApi({
          'GET /dashboard': (_) => json(200, dashboardJson(balances: balances, cards: cards)),
          'GET /news': (_) => json(200, page([])),
        }),
        '/dashboard',
      );
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();

      final card = tester.getRect(find.byType(BalanceCard));
      const padding = AppConstants.spacingLG;
      expect(card.width / card.height, closeTo(16 / 9, 0.01));
      expect(tester.getRect(find.text('Ukupan balans')).top, closeTo(card.top + padding, 4));
      expect(tester.getRect(find.text(count)).bottom, closeTo(card.bottom - padding, 1));
      expect(tester.getRect(find.text(count)).right, closeTo(card.right - padding, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('prazno stanje: nula, poziv da se doda kartica i bez brzih akcija', (tester) async {
    await pumpAt(tester, api(dashboardJson()), '/dashboard');

    expect(find.text('Dobro došli,'), findsOneWidget);
    expect(find.text('Amra Hodžić'), findsOneWidget);
    expect(find.text('0,00 BAM'), findsOneWidget);
    expect(find.text('Dodajte karticu da biste primali i slali novac.'), findsOneWidget);
    expect(find.text('Još nemate karticu'), findsOneWidget);
    expect(find.text('Još nema transakcija'), findsOneWidget);
    // Prazna stanja su kartice iz 1d, a ne opšte prazno stanje
    expect(find.byType(AddCardPrompt), findsOneWidget);
    expect(find.byType(NoTransactionsCard), findsOneWidget);
    expect(find.text('Pošalji'), findsNothing);
    expect(find.text('Usluge'), findsNothing);
    expect(find.byTooltip('Sakrij iznose'), findsNothing);

    await tester.tap(find.text('Dodaj virtuelnu karticu'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nova kartica'), findsOneWidget);
  });

  testWidgets('s podacima: balans po valuti, kartice, transakcije i usluge, bez modula koji još ne rade',
      (tester) async {
    await pumpAt(
      tester,
      api(dashboardJson(
        balances: [balanceJson('BAM', 3475.78), balanceJson('EUR', 400)],
        cards: [cardJson(), eurCard()],
        transactions: [transactionJson()],
      )),
      '/dashboard',
    );

    expect(find.text('Dobro došli,'), findsNothing);
    expect(find.text('Amra Hodžić'), findsOneWidget);
    // Zaglavlje je visoko kao avatar (1b: 44), koji vodi na profil
    expect(tester.getSize(find.byTooltip('Profil')).height, AppConstants.greetingAvatarSize);
    expect(find.text('3.475,78 BAM'), findsOneWidget);
    // Stanje kartica nije na Početnoj, pa je EUR samo u kartici balansa
    expect(find.text('400,00 EUR'), findsOneWidget);
    expect(find.byType(TorvinCard), findsNWidgets(2));
    expect(actionEnabled(tester, 'Zatraži'), isTrue);
    // Kartice napretka su između karusela i zadnjih transakcija (1b), pa su transakcije niže
    await tester.scrollUntilVisible(find.text('Marko Petrović'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Marko Petrović'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Omiljeni primaoci'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Omiljeni primaoci'), findsOneWidget);
    expect(find.text('Zahtjevi za novac'), findsOneWidget);
    expect(find.text('2 na čekanju'), findsOneWidget);
    expect(find.text('Trajni nalozi'), findsOneWidget);
    expect(find.text('3 aktivna'), findsOneWidget);
    // Zahtjevi i nalozi su prvi red, kao u 1b, a omiljeni ispod
    expect(
      tester.getTopLeft(find.text('Zahtjevi za novac')).dx,
      lessThan(tester.getTopLeft(find.text('Trajni nalozi')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Zahtjevi za novac')).dy,
      lessThan(tester.getTopLeft(find.text('Omiljeni primaoci')).dy),
    );
    // Datum je u zaglavlju grupe, a u redu smjer
    expect(
      find.text(DateFormatter.dayHeader(DateTime.parse('2026-11-20T09:15:00Z')).toUpperCase(), skipOffstage: false),
      findsOneWidget,
    );
    expect(find.textContaining('Poslano', skipOffstage: false), findsOneWidget);
    // Privremena dugmad stare Početne su nestala, a moduli koji još ne rade se ne prikazuju. "Obavijesti" je tab u
    // donjoj traci, pa se traži samo u sadržaju Početne
    for (final missing in ['Pošalji novac', 'Obavijesti', 'Asistent']) {
      expect(
        find.descendant(of: find.byType(DashboardScreen), matching: find.text(missing)),
        findsNothing,
        reason: missing,
      );
    }
  });

  testWidgets('oko sakrije ukupan balans, a drugi dodir ga vrati', (tester) async {
    await pumpAt(
      tester,
      api(dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()], transactions: [transactionJson()])),
      '/dashboard',
    );
    expect(find.text('1.245,00 BAM'), findsOneWidget);
    // Oko je veliko kao u 1b, bez dodirne površine 48 koja bi povisila karticu balansa
    expect(tester.getSize(find.byTooltip('Sakrij iznose')), const Size.square(AppConstants.iconSize));

    await tester.tap(find.byTooltip('Sakrij iznose'));
    await tester.pumpAndSettle();
    expect(find.text('1.245,00 BAM'), findsNothing);
    expect(find.text('${MoneyText.hiddenDigits} BAM'), findsOneWidget);

    await tester.tap(find.byTooltip('Prikaži iznose'));
    await tester.pumpAndSettle();
    expect(find.text('1.245,00 BAM'), findsOneWidget);
  });

  testWidgets('bez aktivne kartice Pošalji, Zatraži i QR su onemogućeni uz jedan razlog', (tester) async {
    await pumpAt(
      tester,
      api(dashboardJson(
        balances: [balanceJson('BAM', 0)],
        cards: [cardJson(status: 'Pending', statusName: 'Na čekanju')],
      )),
      '/dashboard',
    );

    expect(actionEnabled(tester, 'Pošalji'), isFalse);
    expect(actionEnabled(tester, 'Zatraži'), isFalse);
    expect(actionEnabled(tester, 'QR'), isFalse);
    expect(actionEnabled(tester, 'Dodaj karticu'), isTrue);
    expect(find.text(noActiveCardMessage), findsOneWidget);
  });

  testWidgets('QR s aktivnom karticom otvara QR za primanje te kartice', (tester) async {
    final fake = FakeApi({
      'GET /dashboard': (_) => json(200, dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()])),
      'GET /cards/7': (_) => json(200, cardJson()),
      'GET /cards/7/receive-code': (_) =>
          json(200, {'code': 'torvin:v1:kod', 'amount': null, 'expiresAt': '2026-11-20T09:30:00Z'}),
    });
    await pumpAt(tester, fake, '/dashboard');
    expect(actionEnabled(tester, 'QR'), isTrue);
    expect(find.text(noActiveCardMessage), findsNothing);

    await tester.tap(find.text('QR'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'QR za primanje'), findsOneWidget);
    expect(fake.sent('GET', '/cards/7/receive-code'), hasLength(1));
  });

  testWidgets('pet otvorenih kartica onemogućava "Dodaj karticu" uz razlog', (tester) async {
    await pumpAt(
      tester,
      api(dashboardJson(
        balances: [balanceJson('BAM', 100)],
        cards: [for (var i = 0; i < maxOpenCards; i++) cardJson(id: i + 1, last4: '000$i')],
      )),
      '/dashboard',
    );

    expect(actionEnabled(tester, 'Dodaj karticu'), isFalse);
    expect(actionEnabled(tester, 'Pošalji'), isTrue);
    expect(find.text(tooManyCardsMessage), findsOneWidget);
  });

  testWidgets('samo prijavljene kartice: balans ostaje, a nudi se dodavanje otvorene', (tester) async {
    await pumpAt(tester, api(dashboardJson(balances: [balanceJson('BAM', 120)])), '/dashboard');

    expect(find.text('120,00 BAM'), findsOneWidget);
    expect(find.text('Nemate otvorenu karticu'), findsOneWidget);
    expect(find.text('Dobro došli,'), findsNothing);
    expect(find.text('Pošalji'), findsNothing);
  });

  testWidgets('greška pokazuje poruku backenda, a "Pokušaj ponovo" traži Početnu opet', (tester) async {
    final fake = FakeApi({'GET /dashboard': (_) => json(503, {'message': 'Servis trenutno nije dostupan.'})});
    await pumpAt(tester, fake, '/dashboard');

    expect(find.text('Servis trenutno nije dostupan.'), findsOneWidget);
    expect(find.text('Amra Hodžić'), findsOneWidget);
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/dashboard'), hasLength(2));
  });

  testWidgets('povlačenje nadolje traži Početnu ponovo', (tester) async {
    final fake = api(dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()]));
    await pumpAt(tester, fake, '/dashboard');

    await tester.fling(find.text('Ukupan balans'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/dashboard'), hasLength(2));
  });

  testWidgets('povlačenje kad server ne odgovara pokaže grešku, bez neuhvaćenog izuzetka', (tester) async {
    var status = 200;
    final fake = FakeApi({
      'GET /dashboard': (_) => status == 200
          ? json(200, dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()]))
          : json(503, {'message': 'Servis trenutno nije dostupan.'}),
    });
    await pumpAt(tester, fake, '/dashboard');

    status = 503;
    await tester.fling(find.text('Ukupan balans'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Servis trenutno nije dostupan.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('poslije odjave i prijave drugog korisnika nema balansa prethodnog', (tester) async {
    var total = 1245.0;
    final fake = FakeApi({
      'GET /dashboard': (_) => json(200, dashboardJson(balances: [balanceJson('BAM', total)])),
      'POST /auth/logout': (_) => http.Response('', 204),
      'POST /auth/login': (_) => json(200, {
            'token': 'token-456',
            'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
            'role': 'User',
            'firstName': 'Tarik',
            'lastName': 'Hadžić',
          }),
    });
    final container = await pumpAt(tester, fake, '/dashboard');
    expect(find.text('Amra Hodžić'), findsOneWidget);

    await container.read(authControllerProvider.notifier).signOut();
    await tester.pumpAndSettle();
    total = 50;
    await container
        .read(authControllerProvider.notifier)
        .signIn(login: 'tarik', password: 'Lozinka1!', app: ClientApp.mobile);
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/dashboard');
    await tester.pumpAndSettle();

    expect(find.text('Tarik Hadžić'), findsOneWidget);
    expect(find.text('1.245,00 BAM'), findsNothing);
    expect(find.text('50,00 BAM'), findsOneWidget);
  });

  group('greeting', () {
    DateTime at(int hour, int minute) => DateTime(2026, 11, 29, hour, minute);

    test('po satu: jutro od 4, dan od 12, veče od 18', () {
      expect(greeting(at(3, 59), isNewUser: false), 'Dobro veče');
      expect(greeting(at(4, 0), isNewUser: false), 'Dobro jutro');
      expect(greeting(at(11, 59), isNewUser: false), 'Dobro jutro');
      expect(greeting(at(12, 0), isNewUser: false), 'Dobar dan');
      expect(greeting(at(17, 59), isNewUser: false), 'Dobar dan');
      expect(greeting(at(18, 0), isNewUser: false), 'Dobro veče');
    });

    test('korisnik bez ijedne kartice dobija "Dobro došli" u bilo koje doba', () {
      expect(greeting(at(9, 0), isNewUser: true), 'Dobro došli');
      expect(greeting(at(22, 0), isNewUser: true), 'Dobro došli');
    });
  });

  testWidgets('broj zahtjeva na čekanju: tačan upit, a greška je napomena ispod Usluga', (tester) async {
    final fake = api(dashboardJson(balances: [balanceJson('BAM', 0)], cards: [cardJson()]));
    fake.routes['GET /money-requests'] = (_) => json(500, {'message': 'Servis trenutno nije dostupan.'});
    await pumpAt(tester, fake, '/dashboard');
    await tester.scrollUntilVisible(find.text('Zahtjevi za novac'), 200, scrollable: find.byType(Scrollable).first);

    final query = fake.sent('GET', '/money-requests').single.url.queryParameters;
    expect(query, {'page': '1', 'pageSize': '1', 'direction': 'Received', 'status': 'Pending'});
    expect(find.text('Broj nije učitan'), findsOneWidget);
    expect(
      find.text('Broj zahtjeva na čekanju se nije učitao. Servis trenutno nije dostupan.'),
      findsOneWidget,
    );
  });

  testWidgets('broj aktivnih naloga: tačan upit, a greška je napomena ispod Usluga', (tester) async {
    final fake = api(dashboardJson(balances: [balanceJson('BAM', 0)], cards: [cardJson()]));
    fake.routes['GET /standing-orders'] = (_) => json(500, {'message': 'Servis trenutno nije dostupan.'});
    await pumpAt(tester, fake, '/dashboard');
    await tester.scrollUntilVisible(find.text('Trajni nalozi'), 200, scrollable: find.byType(Scrollable).first);

    final query = fake.sent('GET', '/standing-orders').single.url.queryParameters;
    expect(query, {'page': '1', 'pageSize': '1', 'status': 'Active'});
    expect(find.text('Broj nije učitan'), findsOneWidget);
    expect(find.text('Broj aktivnih naloga se nije učitao. Servis trenutno nije dostupan.'), findsOneWidget);

    await tester.ensureVisible(find.text('Trajni nalozi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trajni nalozi'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Trajni nalozi'), findsOneWidget);
  });

  testWidgets('povlačenje nadolje ponovo traži broj aktivnih naloga, pa greška nestaje', (tester) async {
    var status = 500;
    final fake = api(dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()]));
    fake.routes['GET /standing-orders'] = (_) => status == 500
        ? json(500, {'message': 'Servis trenutno nije dostupan.'})
        : json(200, {...page([]), 'totalCount': 3});
    await pumpAt(tester, fake, '/dashboard');
    // Viši ekran, da je i sekcija trajnih naloga izgrađena dok se povlači
    tester.view.physicalSize = const Size(390, 1200);
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/standing-orders'), hasLength(1));

    status = 200;
    await tester.fling(find.text('Ukupan balans'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Trajni nalozi'), 200, scrollable: find.byType(Scrollable).first);

    expect(fake.sent('GET', '/standing-orders'), hasLength(2));
    expect(find.text('3 aktivna'), findsOneWidget);
    expect(find.textContaining('Broj aktivnih naloga se nije učitao'), findsNothing);
  });

  testWidgets('kartica "Štednja" pokazuje najbliži cilj s trakom, a dodir otvara Štednju', (tester) async {
    final fake = api(dashboardJson(
      balances: [balanceJson('BAM', 1245)],
      cards: [cardJson()],
      topSavingsGoal: savingsGoalJson(),
    ));
    fake.routes['GET /savings-goals'] = (_) => json(200, page([savingsGoalJson()]));
    await pumpAt(tester, fake, '/dashboard');

    await tester.scrollUntilVisible(find.text('Auto'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('1.240,00 BAM'), findsOneWidget);
    expect(find.text('62%'), findsOneWidget);

    await tester.ensureVisible(find.text('Auto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Štednja'), findsOneWidget);
  });

  testWidgets('bez aktivnog cilja kartica "Štednja" poziva da se napravi cilj', (tester) async {
    await pumpAt(tester, api(dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()])), '/dashboard');

    await tester.scrollUntilVisible(find.text('Nema aktivnog cilja'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Štednja'), findsOneWidget);
    expect(find.text('Postavi cilj'), findsOneWidget);
  });

  testWidgets('kartica "Budžet" pokazuje potrošeno u mjesecu, traku i stanje, a dodir otvara Budžet', (tester) async {
    final fake = api(dashboardJson(
      balances: [balanceJson('BAM', 1245)],
      cards: [cardJson()],
      monthBudget: {
        'currencyCode': 'BAM',
        'year': 2026,
        'month': 5,
        'limitAmount': 1000,
        'spentAmount': 850,
        'percent': 85,
        'state': 'Near',
      },
    ));
    fake.routes['GET /budgets'] = (_) => json(200, page([budgetJson()]));
    await pumpAt(tester, fake, '/dashboard');

    await tester.scrollUntilVisible(find.text('850,00 BAM'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('85%'), findsOneWidget);
    expect(find.text('850,00 BAM'), findsOneWidget);
    expect(find.text('Blizu limita'), findsOneWidget);
    // Tačka 8 i razmak 6 kao u 1b, a ne 7 i 4 iz reda liste
    final status = tester.widget<StatusLabel>(find.byType(StatusLabel));
    expect((status.dotSize, status.gap), (AppConstants.statusDotSize, AppConstants.chipGap));

    await tester.ensureVisible(find.text('850,00 BAM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('850,00 BAM'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Budžet'), findsOneWidget);
  });

  testWidgets('bez budžeta kartica "Budžet" poziva da se postavi limit', (tester) async {
    await pumpAt(tester, api(dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()])), '/dashboard');

    await tester.scrollUntilVisible(find.text('Postavi budžet'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Budžet'), findsOneWidget);
    expect(find.text('${DateFormatter.monthName(DateTime.now().month)} nije postavljen'), findsOneWidget);
  });
}
