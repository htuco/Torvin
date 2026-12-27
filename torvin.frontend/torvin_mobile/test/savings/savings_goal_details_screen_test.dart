import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

void main() {
  Map<String, dynamic> movementJson({String type = 'Deposit', double amount = 200}) => {
        'id': 1,
        'type': type,
        'amount': amount,
        'cardId': 7,
        'cardName': 'Glavna',
        'cardLast4': '4821',
        'createdAt': '2026-11-20T09:15:00Z',
      };

  FakeApi api(Map<String, dynamic> goal, {List<Map<String, dynamic>> movements = const []}) => FakeApi({
        'GET /savings-goals/3': (_) => json(200, goal),
        'GET /savings-goals/3/movements': (_) => json(200, page(movements)),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page([cardJson()])),
        'POST /savings-goals/3/deposit': (_) => json(200, goal),
        'POST /savings-goals/3/withdraw': (_) => json(200, goal),
        'DELETE /savings-goals/3': (_) => http.Response('', 204),
        'GET /savings-goals': (_) => json(200, page([])),
      });

  Finder inDialog(Finder finder) => find.descendant(of: find.byType(TorvinDialog), matching: finder);

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(find.ancestor(of: find.text(label), matching: find.byWidgetPredicate(
            (widget) => widget is ButtonStyleButton,
          )).first).onPressed !=
      null;

  testWidgets('napredak, podaci i historija: uplata je plus, povlačenje minus', (tester) async {
    await pumpAt(
      tester,
      api(savingsGoalJson(deadline: '2027-06-01', daysLeft: 160),
          movements: [movementJson(), movementJson(type: 'Withdrawal', amount: 50)]),
      '/savings/3',
    );

    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('62 % od 2.000,00 BAM'), findsOneWidget);
    expect(find.text('760,00 BAM'), findsOneWidget);
    expect(find.text('01.06.2027'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Povlačenje'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('+200,00 BAM'), findsOneWidget);
    expect(find.text('${MoneyFormatter.minus}50,00 BAM'), findsOneWidget);
  });

  testWidgets('filter historije ide na server, a prazan rezultat vraća na sve', (tester) async {
    final fake = api(savingsGoalJson(), movements: [movementJson()]);
    fake.routes['GET /savings-goals/3/movements'] = (request) =>
        json(200, page([if (request.url.queryParameters['type'] != 'Withdrawal') movementJson()]));
    await pumpAt(tester, fake, '/savings/3');
    Future<void> tap(String label) async {
      await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Povlačenja');
    expect(fake.sent('GET', '/savings-goals/3/movements').last.url.queryParameters['type'], 'Withdrawal');
    expect(find.text('Nema povlačenja'), findsOneWidget);

    await tap('Prikaži sve');
    expect(fake.sent('GET', '/savings-goals/3/movements').last.url.queryParameters.containsKey('type'), isFalse);
    expect(find.text('+200,00 BAM'), findsOneWidget);
  });

  testWidgets('cilj bez kretanja nema filter', (tester) async {
    await pumpAt(tester, api(savingsGoalJson()), '/savings/3');
    await tester.scrollUntilVisible(find.text('Još nema uplata'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Povlačenja'), findsNothing);
  });

  testWidgets('uplata šalje karticu i iznos iz dijaloga i javlja uspjeh', (tester) async {
    final fake = api(savingsGoalJson());
    await pumpAt(tester, fake, '/savings/3');

    await tester.tap(find.text('Uplati'));
    await tester.pumpAndSettle();
    expect(find.text('Uplata na cilj'), findsOneWidget);
    await tester.enterText(inDialog(find.descendant(of: find.byType(AmountField), matching: find.byType(TextField))), '50,00');
    await tester.tap(inDialog(find.text('Uplati')));
    await tester.pumpAndSettle();

    final sent = fake.sent('POST', '/savings-goals/3/deposit');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'cardId': 7, 'amount': 50});
    expect(find.text('Uplata na „Auto” je uspjela.'), findsOneWidget);
  });

  testWidgets('greška iznosa sa servera stoji ispod polja u dijalogu, a dijalog ostaje otvoren', (tester) async {
    final fake = api(savingsGoalJson());
    fake.routes['POST /savings-goals/3/withdraw'] = (_) => json(400, {
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'amount': ['Na cilju je 1.240,00 BAM. Više od toga se ne može povući.'],
          },
        });
    await pumpAt(tester, fake, '/savings/3');

    await tester.tap(find.text('Povuci'));
    await tester.pumpAndSettle();
    await tester.enterText(inDialog(find.descendant(of: find.byType(AmountField), matching: find.byType(TextField))), '5.000,00');
    await tester.tap(inDialog(find.text('Povuci')));
    await tester.pumpAndSettle();

    expect(find.byType(TorvinDialog), findsOneWidget);
    expect(inDialog(find.text('Na cilju je 1.240,00 BAM. Više od toga se ne može povući.')), findsOneWidget);
  });

  testWidgets('cilj s novcem se ne briše, a prazan cilj ima povlačenje sivo', (tester) async {
    await pumpAt(tester, api(savingsGoalJson()), '/savings/3');
    expect(enabled(tester, 'Obriši cilj'), isFalse);
    expect(find.text('Cilj s novcem se ne briše. Prvo povucite 1.240,00 BAM s cilja.'), findsOneWidget);
  });

  testWidgets('brisanje praznog cilja traži potvrdu, pa se vraća nazad', (tester) async {
    final fake = api(savingsGoalJson(saved: 0, percent: 0));
    fake.routes['GET /savings-goals'] = (_) => json(200, page([savingsGoalJson(saved: 0, percent: 0)]));
    await pumpAt(tester, fake, '/savings');
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();

    expect(enabled(tester, 'Povuci'), isFalse);
    expect(find.text('Na cilju još nema novca za povlačenje.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Obriši cilj'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Obriši cilj'));
    await tester.pumpAndSettle();
    expect(find.text('Obrisati cilj „Auto”?'), findsOneWidget);
    final loads = fake.sent('GET', '/savings-goals/3').length;
    final lists = fake.sent('GET', '/savings-goals').length;
    await tester.tap(inDialog(find.text('Obriši cilj')));
    await tester.pumpAndSettle();

    // Obrisan cilj se ne traži ponovo dok ekran odlazi
    expect(fake.sent('GET', '/savings-goals/3'), hasLength(loads));
    // Lista i sažetak iznad nje
    expect(fake.sent('GET', '/savings-goals'), hasLength(lists + 2));

    expect(fake.sent('DELETE', '/savings-goals/3'), hasLength(1));
    expect(find.text('Cilj „Auto” je obrisan.'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Štednja'), findsOneWidget);
  });

  testWidgets('bez aktivne kartice u valuti cilja uplata je siva uz razlog', (tester) async {
    final fake = api(savingsGoalJson());
    fake.routes['GET /cards'] = (_) => json(200, page([cardJson(currency: 'EUR')]));
    await pumpAt(tester, fake, '/savings/3');

    expect(enabled(tester, 'Uplati'), isFalse);
    expect(find.text('Uplata i povlačenje traže aktivnu karticu u valuti BAM.'), findsOneWidget);
  });
}
