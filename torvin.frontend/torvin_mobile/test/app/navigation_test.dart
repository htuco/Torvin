import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/app/router/app_routes.dart';
import 'package:torvin_mobile/features/cards/presentation/cards_screen.dart';
import 'package:torvin_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:torvin_mobile/features/transactions/presentation/transactions_screen.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api() => FakeApi({
        'GET /dashboard': (_) => json(200, dashboardJson(
              balances: [balanceJson('BAM', 1245)],
              cards: [cardJson()],
              transactions: [transactionJson()],
            )),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards/7': (_) => json(200, cardJson()),
        'GET /cards/7/movements': (_) => json(200, page([movementJson(transactionJson())])),
        'GET /transactions': (_) => json(200, page([transactionJson()])),
        'GET /transactions/1': (_) => json(200, transactionJson()),
        'GET /favorite-recipients': (_) => json(200, page([])),
        'GET /notifications': (_) => json(200, page([])),
      });

  // Isti tekst može imati i naslov ekrana ("Kartice"), a donja traka je u stablu Scaffolda poslije tijela
  Finder tab(String label) => find.text(label).last;

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(tab(label));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('traka ima Početna, Kartice, Transakcije i Obavijesti, a dodir mijenja ekran', (tester) async {
    await pumpAt(tester, api(), '/dashboard');

    expect(find.text('Početna'), findsOneWidget);
    expect(find.text('Kartice'), findsOneWidget);
    expect(find.text('Transakcije'), findsOneWidget);
    expect(find.text('Obavijesti'), findsOneWidget);

    await tapTab(tester, 'Kartice');
    expect(find.byType(CardsScreen), findsOneWidget);
    await tapTab(tester, 'Transakcije');
    expect(find.byType(TransactionsScreen), findsOneWidget);
    await tapTab(tester, 'Obavijesti');
    expect(find.byType(NotificationsScreen), findsOneWidget);
    await tapTab(tester, 'Početna');
    expect(find.text('Ukupan balans'), findsOneWidget);
  });

  testWidgets('tab pamti otvoren ekran, a ponovni dodir na aktivan tab vraća na njegovu listu', (tester) async {
    await pumpAt(tester, api(), '/dashboard');
    await tapTab(tester, 'Kartice');
    await tester.tap(find.text('Glavna •••• 4821'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Debitna kartica'), findsOneWidget);

    await tapTab(tester, 'Početna');
    expect(find.text('Ukupan balans'), findsOneWidget);
    await tapTab(tester, 'Kartice');
    expect(find.widgetWithText(AppBar, 'Debitna kartica'), findsOneWidget);

    await tapTab(tester, 'Kartice');
    expect(find.byType(CardsScreen), findsOneWidget);
  });

  testWidgets('Nazad na detaljima kartice vraća na listu, a na listi vodi na Početnu', (tester) async {
    await pumpAt(tester, api(), '/dashboard');
    await tapTab(tester, 'Kartice');
    await tester.tap(find.text('Glavna •••• 4821'));
    await tester.pumpAndSettle();

    await back(tester);
    expect(find.byType(CardsScreen), findsOneWidget);

    await back(tester);
    expect(find.text('Ukupan balans'), findsOneWidget);
  });

  testWidgets('poslije "Na početnu" tab Transakcije pokazuje listu, a ne potvrdu slanja', (tester) async {
    final container = await pumpAt(tester, api(), '/transactions');
    final sent = TransactionResponse.fromJson(transactionJson());
    container.read(routerProvider).push(AppRoutes.transactionSent, extra: sent);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Novac je poslan'), findsOneWidget);

    await tester.tap(find.text('Na početnu'));
    await tester.pumpAndSettle();
    expect(find.text('Ukupan balans'), findsOneWidget);

    await tapTab(tester, 'Transakcije');
    expect(find.byType(TransactionsScreen), findsOneWidget);
    expect(find.text('Novac je poslan'), findsNothing);
  });

  testWidgets('detalji transakcije otvoreni iz kartice ostaju u tabu Kartice, a Nazad vraća na karticu',
      (tester) async {
    await pumpAt(tester, api(), '/cards/7');
    await tester.scrollUntilVisible(find.text('Marko Petrović'), 200, scrollable: find.byType(Scrollable).first);
    // Red može ostati ispod docka, pa se prvo doskrola na vrh
    await tester.ensureVisible(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Detalji transakcije'), findsOneWidget);

    await back(tester);
    expect(find.widgetWithText(AppBar, 'Debitna kartica'), findsOneWidget);
  });
}
