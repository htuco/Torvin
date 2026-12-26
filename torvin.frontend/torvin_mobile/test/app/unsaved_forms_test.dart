import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/router/app_router.dart';

import '../support/fake_api.dart';

void main() {
  FakeApi api() => FakeApi({
    'GET /dashboard': (_) => json(200, dashboardJson()),
    'GET /card-statuses': (_) => json(200, page(cardStatusesJson)),
    'GET /card-types': (_) => json(200, page([
      {'id': 1, 'name': 'Debitna'},
    ])),
    'GET /cards': (_) => json(200, page([cardJson()])),
    'GET /currencies': (_) => json(200, page([
      {'id': 1, 'code': 'BAM', 'name': 'Konvertibilna marka'},
    ])),
    'GET /favorite-recipients': (_) => json(200, page([])),
    'PUT /me': (_) => json(200, profileJson(firstName: 'Amina')),
  });

  // Neobavezno polje ima dopisano "(opciono)" u istom tekstu
  Finder input(String label) => find.ancestor(
    of: find.textContaining(RegExp('^$label'), findRichText: true),
    matching: find.byType(TorvinTextField),
  );

  final question = find.text('Odbaciti izmjene?');

  /// Otvara formu iznad Početne i vraća način da se otvori ponovo.
  Future<Future<void> Function()> open(WidgetTester tester, FakeApi fake, String path) async {
    final container = await pumpAt(tester, fake, '/dashboard');
    Future<void> push() async {
      unawaited(container.read(routerProvider).push<void>(path));
      await tester.pumpAndSettle();
    }

    await push();
    return push;
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    final field = find.descendant(
      of: input(label),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, text);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  for (final (path, label) in [
    ('/transactions/new', 'Napomena'),
    ('/money-requests/new', 'Poruka'),
    ('/cards/new', 'Naziv'),
    ('/profile', 'Ime'),
  ]) {
    testWidgets('$path: Nazad s unosom pita, a prazna forma ne pita', (tester) async {
      final fake = api();
      final reopen = await open(tester, fake, path);
      await back(tester);
      expect(question, findsNothing);
      expect(input(label), findsNothing);

      await reopen();
      await type(tester, label, 'Proba');
      await back(tester);
      expect(question, findsOneWidget);
      await tester.tap(find.text('Odbaci'));
      await tester.pumpAndSettle();
      expect(input(label), findsNothing);
      expect(fake.requests.where((request) => request.method != 'GET'), isEmpty);
    });
  }

  testWidgets('sačuvan profil više nije nesačuvan unos', (tester) async {
    await open(tester, api(), '/profile');
    await type(tester, 'Ime', 'Amina');
    await tester.ensureVisible(find.text('Sačuvaj'));
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    await back(tester);
    expect(question, findsNothing);
    expect(input('Ime'), findsNothing);
  });
}
