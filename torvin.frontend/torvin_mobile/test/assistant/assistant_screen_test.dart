import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/assistant/data/assistant_suggestions.dart';
import 'package:torvin_mobile/features/assistant/presentation/assistant_message.dart';
import 'package:torvin_mobile/features/assistant/presentation/assistant_screen.dart';
import 'package:torvin_mobile/features/assistant/presentation/vin_avatar.dart';
import 'package:torvin_mobile/features/assistant/presentation/vin_pose.dart';
import 'package:torvin_mobile/features/cards/data/card_providers.dart';
import 'package:torvin_mobile/features/cards/presentation/virtual_card_view.dart';
import 'package:torvin_mobile/features/transactions/presentation/new_transaction_screen.dart';
import 'package:torvin_mobile/features/transactions/presentation/transaction_tile.dart';

import '../support/fake_api.dart';

Map<String, dynamic> messageJson(String role, String content, {List<Map<String, dynamic>> sources = const []}) =>
    {'role': role, 'content': content, 'sources': sources, 'createdAt': '2026-11-20T09:15:00Z'};

Map<String, dynamic> sourceJson(String description, {int? id = 7, String type = 'Kartica'}) =>
    {'type': type, 'description': description, 'id': id};

void main() {
  /// Historija je najnovije prvo, a uspješno pitanje dodaje par poruka kao server.
  FakeApi api({List<Map<String, dynamic>>? messages, http.Response? answer}) {
    final items = [...?messages];
    return FakeApi({
      'GET /assistant/messages': (_) => json(200, page(items)),
      'POST /assistant/messages': (request) {
        if (answer != null) {
          return answer;
        }
        final question = RegExp('"question":"(.*)"').firstMatch(request.body)!.group(1)!;
        items.insertAll(0, [messageJson('Assistant', 'Otvorite karticu.'), messageJson('User', question)]);
        return json(200, {'answer': 'Otvorite karticu.', 'sources': <Object>[], 'createdAt': '2026-11-20T09:15:00Z'});
      },
      'DELETE /assistant/conversation': (_) {
        items.clear();
        return http.Response('', 204);
      },
      'GET /cards/7': (_) => json(200, cardJson()),
    });
  }

  VinState vin(WidgetTester tester) => tester.widget<VinAvatar>(find.byType(VinAvatar)).state;

  IconButton button(WidgetTester tester, IconData icon) =>
      tester.widget<IconButton>(find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)));

  testWidgets('prazan razgovor ima prijedloge i napomenu, a nova konverzacija je onemogućena', (tester) async {
    await pumpAt(tester, api(), '/assistant');

    expect(find.text('Zdravo, ja sam Vin.'), findsOneWidget);
    expect(find.text('Zašto je transakcija na čekanju?'), findsOneWidget);
    expect(find.text('Asistent ne daje finansijske savjete'), findsOneWidget);
    expect(button(tester, LucideIcons.squarePen).onPressed, isNull);
    expect(vin(tester), VinState.hello);
  });

  testWidgets('prijedlog šalje pitanje i prikaže odgovor', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/assistant');

    await tester.tap(find.text('Kako da blokiram karticu?'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/assistant/messages').single.body, contains('Kako da blokiram karticu?'));
    expect(find.text('Otvorite karticu.'), findsOneWidget);
    expect(find.byType(TypingBubble), findsNothing);
    expect(vin(tester), VinState.answering);
  });

  testWidgets('greška servera zadržava pitanje i prikaže poruku ispod polja', (tester) async {
    const limit = 'Dostigli ste dnevni broj pitanja. Pokušajte sutra.';
    await pumpAt(tester, api(answer: json(400, {'message': limit})), '/assistant');

    await tester.enterText(find.byType(TextField), 'Gdje je moja uplata?');
    await tester.tap(find.byIcon(LucideIcons.arrowUp));
    await tester.pumpAndSettle();

    expect(find.text(limit), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Gdje je moja uplata?');

    await tester.enterText(find.byType(TextField), 'Gdje je uplata?');
    await tester.pumpAndSettle();
    expect(find.text(limit), findsNothing);
  });

  testWidgets('prazno pitanje se ne šalje', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/assistant');

    await tester.tap(find.byIcon(LucideIcons.arrowUp));
    await tester.pumpAndSettle();

    expect(find.text('Unesite pitanje.'), findsOneWidget);
    expect(fake.sent('POST', '/assistant/messages'), isEmpty);
  });

  testWidgets('dok čeka odgovor piše "piše…" i drugo pitanje se ne može poslati', (tester) async {
    final fake = FakeApi({...api().routes}, delay: const Duration(seconds: 1));
    await pumpAt(tester, fake, '/assistant', settle: false);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.enterText(find.byType(TextField), 'Gdje je moja kartica?');
    await tester.tap(find.byIcon(LucideIcons.arrowUp));
    await tester.pump();

    expect(find.byType(TypingBubble), findsOneWidget);
    expect(button(tester, LucideIcons.arrowUp).onPressed, isNull);
    expect(vin(tester), VinState.thinking);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('kartica iz izvora se crta kao kartica i otvara svoj ekran', (tester) async {
    final fake = api(messages: [
      messageJson('Assistant', '**Evo** kartice.\n- jedna', sources: [sourceJson('•••• 4821')]),
    ]);
    fake.routes['GET /cards'] = (_) => json(200, page([cardJson()]));
    await pumpAt(tester, fake, '/assistant');

    expect(find.text('Evo kartice.\n• jedna'), findsOneWidget);
    expect(find.byType(VirtualCardView), findsOneWidget);
    expect(find.text('Kartica: •••• 4821'), findsNothing);

    await tester.tap(find.byType(VirtualCardView));
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/cards/7'), isNotEmpty);
  });

  testWidgets('transakcije su redovi kao u historiji, 3 pa ostale na zahtjev, uz jedan poziv', (tester) async {
    final fake = api(messages: [
      messageJson('Assistant', 'Evo.', sources: [
        for (var i = 1; i <= 5; i++) sourceJson('red $i', id: i, type: 'Transakcija'),
      ]),
    ]);
    fake.routes['GET /transactions'] =
        (_) => json(200, page([for (var i = 1; i <= 5; i++) {...transactionJson(), 'id': i}]));
    await pumpAt(tester, fake, '/assistant');

    expect(find.byType(TransactionTile), findsNWidgets(3));
    await tester.tap(find.text('još 2'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionTile, skipOffstage: false), findsNWidgets(5));
    expect(fake.sent('GET', '/transactions'), hasLength(1));
  });

  testWidgets('izvor bez zapisa ostaje tekst servera', (tester) async {
    await pumpAt(
      tester,
      api(messages: [
        messageJson('Assistant', 'Evo.', sources: [sourceJson('•••• 4821', id: null)]),
      ]),
      '/assistant',
    );

    expect(find.text('Kartica: •••• 4821'), findsOneWidget);
    expect(find.byType(VirtualCardView), findsNothing);
  });

  testWidgets('nova konverzacija traži potvrdu i briše razgovor s ekrana', (tester) async {
    final fake = api(messages: [messageJson('User', 'Staro pitanje')]);
    await pumpAt(tester, fake, '/assistant');

    await tester.tap(find.byIcon(LucideIcons.squarePen));
    await tester.pumpAndSettle();
    expect(fake.sent('DELETE', '/assistant/conversation'), isEmpty);
    await tester.tap(find.text('Započni novu'));
    await tester.pumpAndSettle();

    expect(fake.sent('DELETE', '/assistant/conversation'), hasLength(1));
    expect(find.text('Staro pitanje'), findsNothing);
    expect(find.text('Zdravo, ja sam Vin.'), findsOneWidget);
  });

  testWidgets('s otvorenom tastaturom polje stoji tik iznad nje', (tester) async {
    await pumpAt(tester, api(), '/assistant');
    final closed = tester.getBottomLeft(find.text('Asistent ne daje finansijske savjete')).dy;

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    final open = tester.getBottomLeft(find.text('Asistent ne daje finansijske savjete')).dy;
    expect(open, lessThan(closed));
    expect(844 - 320 - open, inInclusiveRange(0, 16));
  });

  testWidgets('promjena kartice osvježi i karticu u razgovoru', (tester) async {
    final fake = api(messages: [messageJson('Assistant', 'Evo.', sources: [sourceJson('•••• 4821')])]);
    fake.routes['GET /cards'] = (_) => json(200, page([cardJson()]));
    await pumpAt(tester, fake, '/assistant');

    fake.routes['GET /cards'] = (_) => json(200, page([cardJson(status: 'Blocked', statusName: 'Blokirana')]));
    refreshCards(tester.element(find.byType(AssistantScreen)) as WidgetRef);
    await tester.pumpAndSettle();

    expect(tester.widget<VirtualCardView>(find.byType(VirtualCardView)).card.cardStatusName, 'Blokirana');
  });

  testWidgets('isto pitanje od ranije ne prolazi kao odgovoreno kad novo nije stiglo do servera', (tester) async {
    final fake = api(
      messages: [messageJson('Assistant', 'Stari odgovor.'), messageJson('User', 'Kako da blokiram karticu?')],
    );
    fake.routes['POST /assistant/messages'] = (_) => throw http.ClientException('prekid');
    await pumpAt(tester, fake, '/assistant');

    await tester.enterText(find.byType(TextField), 'Kako da blokiram karticu?');
    await tester.tap(find.byIcon(LucideIcons.arrowUp));
    await tester.pumpAndSettle();

    expect(find.text(ApiClient.unreachableMessage), findsOneWidget);
    expect(vin(tester), VinState.error);
  });

  testWidgets('snimljeno pitanje se ne vraća u polje kad se razgovor ne učita', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/assistant');
    fake.routes['GET /assistant/messages'] = (_) => json(500, {'message': 'Greška servera.'});

    await tester.enterText(find.byType(TextField), 'Gdje je moja uplata?');
    await tester.tap(find.byIcon(LucideIcons.arrowUp));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(find.text('Pitanje je poslano, ali se razgovor nije učitao. Otvorite ekran ponovo.'), findsOneWidget);
  });

  for (final (entry, finder) in [
    ('Vin u zaglavlju', find.byTooltip('Vin')),
  ]) {
    testWidgets('s Početne razgovor otvara $entry', (tester) async {
      final fake = api();
      fake.routes['GET /dashboard'] =
          (_) => json(
          200, dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()], transactions: [transactionJson()]));
      fake.routes['GET /money-requests'] = (_) => json(200, page([]));
      fake.routes['GET /standing-orders'] = (_) => json(200, page([]));
      await pumpAt(tester, fake, '/dashboard');

      // Pločica je ispod ekrana, pa lista tek skrolom izgradi mrežu
      await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();

      expect(find.text('Zdravo, ja sam Vin.'), findsOneWidget);
    });
  }

  testWidgets('duža lista primalaca se skrati na tri, a uklonjen primalac se ne crta', (tester) async {
    final fake = api(
      messages: [
        messageJson('Assistant', 'Ovo su vaši omiljeni.', sources: [
          for (var id = 1; id <= 6; id++) sourceJson('Omiljeni primalac', id: id, type: 'Primalac'),
        ]),
      ],
    );
    // Šesti izvor više nije među omiljenim
    fake.routes['GET /favorite-recipients'] = (_) =>
        json(200, page([for (var id = 1; id <= 5; id++) favoriteJson(id: id, nickname: 'Primalac broj $id')]));
    await pumpAt(tester, fake, '/assistant');

    expect(find.text('Primalac broj 3'), findsOneWidget);
    expect(find.text('Primalac broj 4'), findsNothing);
    expect(find.textContaining('Primalac: Omiljeni primalac'), findsNothing);

    await tester.tap(find.text('još 2'));
    await tester.pumpAndSettle();
    expect(find.text('Primalac broj 5'), findsOneWidget);
  });

  testWidgets('kad su svi primaoci iz poruke uklonjeni, nema ni naslova "Na osnovu:"', (tester) async {
    final fake = api(
      messages: [
        messageJson('Assistant', 'Ovo su vaši omiljeni.', sources: [
          sourceJson('Omiljeni primalac', id: 3, type: 'Primalac'),
        ]),
      ],
    );
    fake.routes['GET /favorite-recipients'] = (_) => json(200, page([]));
    await pumpAt(tester, fake, '/assistant');

    expect(find.text('Ovo su vaši omiljeni.'), findsOneWidget);
    expect(find.text('Na osnovu:'), findsNothing);
  });

  testWidgets('omiljeni primaoci su redovi sa slikom, a dodir otvara slanje novca', (tester) async {
    final fake = api(
      messages: [
        messageJson('Assistant', 'Ovo su vaši omiljeni.', sources: [
          sourceJson('Omiljeni primalac', id: 3, type: 'Primalac'),
        ]),
        messageJson('User', 'Ko su mi omiljeni?'),
      ],
    );
    fake.routes['GET /favorite-recipients'] = (_) => json(200, page([
      {...favoriteJson(), 'photoUrl': '/favorite-recipients/3/photo?v=1'},
    ]));
    fake.routes['GET /favorite-recipients/3/photo'] = (_) => http.Response.bytes([1, 2, 3], 200);
    await pumpAt(tester, fake, '/assistant');

    expect(find.text('Cimerka'), findsOneWidget);
    expect(find.text('Selma Hadžić · @selma'), findsOneWidget);
    expect(fake.sent('GET', '/favorite-recipients/3/photo'), hasLength(1));

    await tester.tap(find.text('Cimerka'));
    await tester.pumpAndSettle();
    expect(find.byType(NewTransactionScreen), findsOneWidget);
  });

  test('pitanja se rotiraju po tri, a poslije zadnjeg kreću iznova', () {
    final suggestions = AssistantSuggestions();
    final seen = [for (var i = 0; i < 3; i++) suggestions.next()];

    expect(seen.every((page) => page.length == 3), isTrue);
    expect(seen.expand((page) => page).toSet(), AssistantSuggestions.all.toSet());
    expect(suggestions.next(), seen.first);
  });

  testWidgets('iz zaglavlja se otvaraju česta pitanja, pretraga ih suzi, a dodir pokaže odgovor', (tester) async {
    await pumpAt(tester, api(), '/assistant');

    await tester.tap(find.byTooltip('Česta pitanja'));
    await tester.pumpAndSettle();
    expect(find.text('Šta je primarna kartica?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'lozink');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Šta je primarna kartica?'), findsNothing);

    await tester.tap(find.text('Zaboravio sam lozinku.'));
    await tester.pumpAndSettle();
    expect(find.textContaining('važi 30 minuta'), findsOneWidget);
  });
}
