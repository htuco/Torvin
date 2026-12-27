import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

import '../support/fake_api.dart';

void main() {
  Map<String, dynamic> transaction({
    String direction = 'Sent',
    int? categoryId,
    String? categoryName,
    String statusCode = 'Completed',
  }) =>
      {
        ...transactionJson(direction: direction, statusCode: statusCode),
        'transactionCategoryId': categoryId,
        'transactionCategoryName': categoryName,
      };

  FakeApi api(Map<String, dynamic> current) => FakeApi({
        'GET /transactions/1': (_) => json(200, current),
        'GET /favorite-recipients': (_) => json(200, page([])),
        'PUT /transactions/1/category': (_) => json(200, transaction(categoryId: 4, categoryName: 'Zabava')),
      });

  Finder categoryField() => find.widgetWithText(TorvinDropdownField<int?>, 'Kategorija');

  Future<void> choose(WidgetTester tester, String from, String to) async {
    await tester.scrollUntilVisible(categoryField(), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.descendant(of: categoryField(), matching: find.text(from)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(to).last);
    await tester.pumpAndSettle();
  }

  testWidgets('moj trošak: izbor kategorije se odmah snima i javlja uspjeh', (tester) async {
    final fake = api(transaction());
    await pumpAt(tester, fake, '/transactions/1');

    await choose(tester, 'Bez kategorije', 'Zabava');

    final sent = fake.sent('PUT', '/transactions/1/category');
    expect(sent, hasLength(1));
    expect(jsonDecode(sent.single.body), {'transactionCategoryId': 4});
    expect(find.text('Kategorija „Zabava” je sačuvana.'), findsOneWidget);
  });

  testWidgets('"Bez kategorije" briše kategoriju', (tester) async {
    final fake = api(transaction(categoryId: 1, categoryName: 'Hrana'));
    fake.routes['PUT /transactions/1/category'] = (_) => json(200, transaction());
    await pumpAt(tester, fake, '/transactions/1');

    await choose(tester, 'Hrana', 'Bez kategorije');

    expect(jsonDecode(fake.sent('PUT', '/transactions/1/category').single.body), {'transactionCategoryId': null});
    expect(find.text('Kategorija je uklonjena.'), findsOneWidget);
  });

  testWidgets('greška servera: poruka servera, a polje ostaje na staroj kategoriji', (tester) async {
    final fake = api(transaction(categoryId: 1, categoryName: 'Hrana'));
    fake.routes['PUT /transactions/1/category'] =
        (_) => json(403, {'message': 'Kategoriju transakcije dodjeljuje samo pošiljalac.'});
    await pumpAt(tester, fake, '/transactions/1');

    await choose(tester, 'Hrana', 'Zabava');

    expect(find.text('Kategoriju transakcije dodjeljuje samo pošiljalac.'), findsOneWidget);
    expect(find.descendant(of: categoryField(), matching: find.text('Hrana')), findsOneWidget);
  });

  testWidgets('neuspjela transakcija nije trošak, pa nema izbor kategorije', (tester) async {
    await pumpAt(tester, api(transaction(statusCode: 'Failed')), '/transactions/1');

    expect(categoryField(), findsNothing);
  });

  testWidgets('primljena transakcija nema izbor kategorije', (tester) async {
    await pumpAt(tester, api(transaction(direction: 'Received')), '/transactions/1');

    expect(categoryField(), findsNothing);
  });
}
