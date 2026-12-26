import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/widgets/details_panel.dart';
import 'package:torvin_mobile/app/widgets/filters.dart';
import 'package:torvin_mobile/app/widgets/header_add_button.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/app/widgets/dashed_border.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/cards/presentation/cards_screen.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api(http.Response Function(http.Request request) cards) => FakeApi({
        'GET /cards': cards,
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      });

  testWidgets('bez kartica prikazuje prazno stanje s dodavanjem', (tester) async {
    await pumpAt(tester, api((_) => json(200, page([]))), '/cards');

    expect(find.text('Nemate nijednu karticu'), findsOneWidget);
    expect(find.text('Dodaj virtuelnu karticu'), findsOneWidget);
  });

  testWidgets('kartice su na listi s brojem i statusom, a filter šalje ID statusa', (tester) async {
    final fake = api((request) => json(200, page([cardJson(), cardJson(id: 8, last4: '1290', name: null)])));
    await pumpAt(tester, fake, '/cards');

    expect(find.textContaining('2 kartice'), findsOneWidget);
    expect(find.text('Glavna •••• 4821'), findsOneWidget);

    await tester.tap(find.text('Blokirane'));
    await tester.pumpAndSettle();
    final filtered = fake.sent('GET', '/cards').where((r) => r.url.queryParameters['page'] == '1').last;
    expect(filtered.url.queryParameters['cardStatusId'], '3');
  });

  testWidgets('dodavanje kartice je crveno "+" 44, isto kao na ostalim ekranima (dizajn v3 §1)', (tester) async {
    await pumpAt(tester, api((_) => json(200, page([cardJson()]))), '/cards');

    expect(find.byType(HeaderAddButton), findsOneWidget);
    expect(tester.getSize(find.byType(HeaderAddButton)), const Size.square(AppConstants.headerButtonSize));
  });

  testWidgets('filteri valute i tipa idu u upit, a sažetak ih briše (dizajn v3 §6)', (tester) async {
    final fake = FakeApi({
      'GET /cards': (_) => json(200, page([cardJson()])),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'GET /card-types': (_) => json(200, page([{'id': 4, 'name': 'Kreditna'}])),
      'GET /currencies': (_) => json(200, page([{'id': 2, 'code': 'EUR', 'name': 'Euro'}])),
    });
    await pumpAt(tester, fake, '/cards');
    Map<String, String> query() =>
        fake.sent('GET', '/cards').where((r) => r.url.queryParameters['page'] == '1').last.url.queryParameters;
    expect(find.byType(TorvinFilterSummary), findsNothing);

    await tester.tap(find.widgetWithText(TorvinFilterButton, 'Filteri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EUR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kreditna'));
    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();

    expect(query()['currencyId'], '2');
    expect(query()['cardTypeId'], '4');
    expect(find.descendant(of: find.byType(TorvinFilterButton), matching: find.text('2')), findsOneWidget);
    expect(find.byType(TorvinFilterSummary), findsOneWidget);

    await tester.tap(find.text('Očisti filtere'));
    await tester.pumpAndSettle();
    expect(find.byType(TorvinFilterSummary), findsNothing);
  });

  testWidgets('greška servera pokazuje poruku backenda, a "Pokušaj ponovo" traži listu opet', (tester) async {
    var fail = true;
    final fake = api((request) {
      if (request.url.queryParameters['page'] != '1') {
        return json(200, page([]));
      }
      return fail ? json(503, {'message': 'Server trenutno ne odgovara.'}) : json(200, page([cardJson()]));
    });
    await pumpAt(tester, fake, '/cards');

    expect(find.text('Kartice se nisu učitale'), findsOneWidget);
    expect(find.text('Server trenutno ne odgovara.'), findsOneWidget);
    // 1j: zaglavlje je samo naslov
    expect(find.byType(HeaderAddButton), findsNothing);
    expect(find.byType(TorvinFilterRow), findsNothing);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 kartica'), findsOneWidget);
  });

  testWidgets('poslije odjave i prijave drugog korisnika nema kartica prethodnog', (tester) async {
    var cardName = 'Glavna';
    final fake = FakeApi({
      // Lista ima parametar page, a brojanje otvorenih kartica nema
      'GET /cards': (request) => json(200, page([
            if (request.url.queryParameters['page'] == '1') cardJson(name: cardName),
          ])),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'POST /auth/logout': (_) => http.Response('', 204),
      'POST /auth/login': (_) => json(200, {
            'token': 'token-456',
            'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
            'role': 'User',
            'firstName': 'Tarik',
            'lastName': 'Hadžić',
          }),
    });
    final container = await pumpAt(tester, fake, '/cards');
    expect(find.text('Glavna •••• 4821'), findsOneWidget);

    await container.read(authControllerProvider.notifier).signOut();
    await tester.pumpAndSettle();
    cardName = 'Posao';
    await container
        .read(authControllerProvider.notifier)
        .signIn(login: 'tarik', password: 'Lozinka1!', app: ClientApp.mobile);
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/cards');
    await tester.pumpAndSettle();

    expect(find.text('Glavna •••• 4821'), findsNothing);
    expect(find.text('Posao •••• 4821'), findsOneWidget);
  });

  testWidgets('pet otvorenih kartica onemogućava "Nova" uz razlog', (tester) async {
    final fake = api((request) {
      final status = request.url.queryParameters['cardStatusId'];
      // Lista bez filtera ima karticu (inače je to 1i bez "Nova"), a broj po statusu je 3 aktivne i 2 blokirane
      if (status == null) {
        return json(200, page([cardJson()]));
      }
      final total = switch (status) { '2' => 3, '3' => 2, _ => 0 };
      return json(200, {...page([]), 'totalCount': total});
    });
    await pumpAt(tester, fake, '/cards');

    expect(tester.widget<HeaderAddButton>(find.byType(HeaderAddButton)).onPressed, isNull);
    expect(find.text('Možete imati najviše 5 kartica koje nisu zatvorene, prijavljene ni istekle.'), findsOneWidget);
  });

  test('broj kartica s množinom: 1, 2–4, 5+ i 11–14 (1f)', () {
    expect(CardsScreen.countLabel(1), '1 kartica');
    expect(CardsScreen.countLabel(3), '3 kartice');
    expect(CardsScreen.countLabel(5), '5 kartica');
    expect(CardsScreen.countLabel(11), '11 kartica');
    expect(CardsScreen.countLabel(12), '12 kartica');
    expect(CardsScreen.countLabel(21), '21 kartica');
    expect(CardsScreen.countLabel(22), '22 kartice');
  });

  testWidgets('tab nema AppBar, nego naslov 30/38 u sadržaju, a "+" je 24 od ivice (1f)', (tester) async {
    await pumpAt(tester, api((_) => json(200, page([cardJson()]))), '/cards');

    expect(find.descendant(of: find.byType(CardsScreen), matching: find.byType(AppBar)), findsNothing);
    final title = find.descendant(of: find.byType(CardsScreen), matching: find.text('Kartice'));
    expect(tester.widget<Text>(title).style!.fontSize, 30);
    final add = tester.getRect(find.byType(HeaderAddButton));
    expect(tester.getSize(find.byType(CardsScreen)).width - add.right, AppConstants.spacingLG);
  });

  testWidgets('prazna lista je 1i: isprekidana kartica, poruka iz dizajna i "+" u dugmetu', (tester) async {
    await pumpAt(tester, api((_) => json(200, page([]))), '/cards');

    expect(
      find.text('Otvorite virtuelnu karticu za plaćanja i primanje novca. Možete imati do $maxOpenCards kartica.'),
      findsOneWidget,
    );
    final dashed = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is DashedBorder);
    expect(tester.getSize(dashed), const Size(240, 148));
    // Naslov 24 ispod kartice, poruka 16 ispod naslova; zaglavlje je samo naslov (1i)
    final title = tester.getRect(find.text('Nemate nijednu karticu'));
    expect(title.top - tester.getRect(dashed).bottom, AppConstants.noCardsTitleGap);
    final message =
        tester.getRect(find.textContaining('Otvorite virtuelnu karticu za plaćanja i primanje novca.'));
    expect(message.top - title.bottom, AppConstants.spacingMD);
    expect(find.byType(HeaderAddButton), findsNothing);
    expect(find.byType(TorvinFilterRow), findsNothing);
    // Ikona kartice je i u donjoj traci, pa se traži samo na ekranu kartica
    final icon = find.descendant(of: find.byType(CardsScreen), matching: find.byIcon(LucideIcons.creditCard));
    expect(tester.widget<Icon>(icon).size, 32);
    expect(find.descendant(of: find.byType(FilledButton), matching: find.byIcon(LucideIcons.plus)), findsOneWidget);
  });

  testWidgets('filter bez kartica nudi obrubljeno "Prikaži sve", koje vraća sve kartice', (tester) async {
    final fake = api((request) =>
        json(200, page([if (request.url.queryParameters['cardStatusId'] == null) cardJson()])));
    await pumpAt(tester, fake, '/cards');

    await tester.tap(find.text('Blokirane'));
    await tester.pumpAndSettle();
    expect(find.text('Nema kartica za ove filtere'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Prikaži sve'), findsOneWidget);

    await tester.tap(find.text('Prikaži sve'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 kartica'), findsOneWidget);
  });

  testWidgets('dok se učitava, skeleton u obliku snopa, pa sadržaj ne skoči', (tester) async {
    final slow = FakeApi({
      // Upiti po statusu samo broje otvorene kartice
      'GET /cards': (request) => json(200, page([
        if (!request.url.queryParameters.containsKey('cardStatusId')) ...[
          cardJson(),
          cardJson(id: 8, last4: '1290', isDefault: false),
        ],
      ])),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'GET /card-types': (_) => json(200, page([])),
      'GET /currencies': (_) => json(200, page([])),
    }, delay: const Duration(seconds: 1));
    await pumpAt(tester, slow, '/cards', settle: false);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel('Učitavanje'), findsOneWidget);
    final blocks = find.byType(SkeletonBlock);
    // Prvi blok je red s brojem kartica, pa zadnja i prednja kartica
    final back = tester.getRect(blocks.at(1));
    final front = tester.getRect(blocks.at(2));
    final panel = tester.getRect(find.byType(DetailsPanel));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    final cards = find.byType(TorvinCard);
    expect(tester.getRect(cards.first), rectMoreOrLessEquals(back, epsilon: 0.01));
    expect(tester.getRect(cards.last), rectMoreOrLessEquals(front, epsilon: 0.01));
    expect(tester.getRect(find.byType(DetailsPanel)), rectMoreOrLessEquals(panel, epsilon: 0.01));
  });

  testWidgets('uz filter snop stoji na mjestu skeletona, i s jednom karticom', (tester) async {
    final slow = FakeApi({
      'GET /cards': (_) => json(200, page([cardJson()])),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
      'GET /card-types': (_) => json(200, page([])),
      'GET /currencies': (_) => json(200, page([])),
    }, delay: const Duration(seconds: 1));
    await pumpAt(tester, slow, '/cards', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(find.text('Aktivne'));
    await tester.pump();
    final skeleton = tester.getTopLeft(find.byType(SkeletonBlock).at(1)).dy;
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(tester.getTopLeft(find.byType(TorvinCard)).dy, moreOrLessEquals(skeleton, epsilon: 0.01));
  });

  testWidgets('dok traje "Pokušaj ponovo", zaglavlje greške ostaje samo naslov (1j)', (tester) async {
    final slow = FakeApi({
      'GET /cards': (_) => json(503, {'message': 'Server trenutno ne odgovara.'}),
      'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
    }, delay: const Duration(seconds: 1));
    await pumpAt(tester, slow, '/cards', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Kartice se nisu učitale'), findsOneWidget);

    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pump();
    expect(find.text('Kartice se nisu učitale'), findsOneWidget);
    expect(find.byType(HeaderAddButton), findsNothing);
    expect(find.byType(TorvinFilterRow), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });
}
