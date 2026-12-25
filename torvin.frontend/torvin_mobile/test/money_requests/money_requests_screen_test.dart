import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import 'money_request_details_screen_test.dart' show moneyRequestJson;

void main() {
  FakeApi api({List<Map<String, dynamic>> items = const []}) => FakeApi({
        'GET /money-requests': (_) => json(200, page(items)),
        'GET /money-requests/4': (_) => json(200, moneyRequestJson()),
        'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
        'GET /cards': (_) => json(200, page([cardJson()])),
      });

  testWidgets('lista prvo pokazuje primljene, a čipovi mijenjaju smjer i status u upitu', (tester) async {
    final fake = api(items: [moneyRequestJson()]);
    await pumpAt(tester, fake, '/money-requests');

    expect(find.text('Marko Petrović'), findsOneWidget);
    expect(find.text('30,00 BAM'), findsOneWidget);
    expect(fake.sent('GET', '/money-requests').last.url.queryParameters['direction'], 'Received');

    await tester.tap(find.text('Poslani'));
    await tester.pumpAndSettle();
    expect(fake.sent('GET', '/money-requests').last.url.queryParameters['direction'], 'Sent');

    await tester.tap(find.text('Plaćen'));
    await tester.pumpAndSettle();
    final query = fake.sent('GET', '/money-requests').last.url.queryParameters;
    expect(query['direction'], 'Sent');
    expect(query['status'], 'Paid');
  });

  testWidgets('dodir reda otvara detalje zahtjeva', (tester) async {
    await pumpAt(tester, api(items: [moneyRequestJson()]), '/money-requests');

    await tester.tap(find.text('Marko Petrović'));
    await tester.pumpAndSettle();
    expect(find.text('Zahtjev za novac'), findsOneWidget);
    expect(find.text('Prihvati'), findsOneWidget);
  });

  testWidgets('prazna lista nudi novi zahtjev, a prazan filter statusa njegovo uklanjanje', (tester) async {
    await pumpAt(tester, api(), '/money-requests');

    expect(find.text('Nema primljenih zahtjeva'), findsOneWidget);
    expect(find.text('Novi zahtjev'), findsOneWidget);

    await tester.tap(find.text('Odbijen'));
    await tester.pumpAndSettle();
    expect(find.text('Nema rezultata'), findsOneWidget);
    await tester.tap(find.text('Ukloni filter'));
    await tester.pumpAndSettle();
    expect(find.text('Nema primljenih zahtjeva'), findsOneWidget);
  });

  testWidgets('"+" u zaglavlju je kvadrat 44 s ikonom 22, 24 od ivice (dizajn v3)', (tester) async {
    await pumpAt(tester, api(), '/money-requests');

    final button = find.byTooltip('Novi zahtjev');
    final rect = tester.getRect(button);
    expect(rect.size, const Size.square(44));
    expect(tester.view.physicalSize.width / tester.view.devicePixelRatio - rect.right, 24);
    expect(tester.getSize(find.descendant(of: button, matching: find.byType(Icon))), const Size.square(22));
    final style = tester.widget<IconButton>(find.ancestor(of: button, matching: find.byType(IconButton))).style!;
    expect(style.overlayColor!.resolve({WidgetState.pressed}), Colors.transparent);
  });
}
