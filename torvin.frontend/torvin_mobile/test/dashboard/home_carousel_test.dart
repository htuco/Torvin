import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_mobile/features/dashboard/presentation/balance_card.dart';
import 'package:torvin_mobile/features/dashboard/presentation/carousel_dots.dart';
import 'package:torvin_mobile/features/news/presentation/news_details_screen.dart';

import '../support/fake_api.dart';

Map<String, dynamic> _news(int id) => {
  'id': id,
  'title': 'Novost $id s dužim naslovom koji ide u dva reda na telefonu',
  'content': 'Tekst novosti $id.',
  'imageUrl': '/news/$id/image?v=1',
  'publishedAt': '2026-11-20T09:15:00Z',
  'isPublished': true,
  'authorName': 'Admin Torvin',
};

void main() {
  FakeApi api(List<Map<String, dynamic>> news) => FakeApi({
    'GET /dashboard': (_) => json(200, dashboardJson(balances: [balanceJson('BAM', 1245)], cards: [cardJson()])),
    'GET /news': (_) => json(200, page(news)),
    'GET /news/1': (_) => json(200, _news(1)),
    'GET /news/1/image': (_) => json(404, {'message': 'Slika ne postoji.'}),
    'GET /news/2/image': (_) => json(404, {'message': 'Slika ne postoji.'}),
    'GET /news/3/image': (_) => json(404, {'message': 'Slika ne postoji.'}),
  });

  Finder slide(int id) => find.textContaining('Novost $id', skipOffstage: false);

  testWidgets('novosti su strane iza balansa, visine kartice balansa, a tačke prate stranu', (tester) async {
    final fake = api([_news(1), _news(2), _news(3)]);
    await pumpAt(tester, fake, '/dashboard');

    expect(fake.sent('GET', '/news').single.url.queryParameters['pageSize'], '3');
    expect(tester.widget<CarouselDots>(find.byType(CarouselDots).first).count, 4);
    expect(tester.widget<CarouselDots>(find.byType(CarouselDots).first).current, 0);
    final balanceSize = tester.getSize(find.byType(BalanceCard));
    final slideHeight = tester.getSize(find.ancestor(of: slide(1), matching: find.byType(Material)).first).height;
    expect(slideHeight, balanceSize.height);

    await tester.fling(find.byType(BalanceCard), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(tester.widget<CarouselDots>(find.byType(CarouselDots).first).current, 1);
    expect(find.textContaining('Novost 1').hitTestable(), findsOneWidget);
  });

  testWidgets('dodir na novost otvara detalje', (tester) async {
    await pumpAt(tester, api([_news(1)]), '/dashboard');
    await tester.fling(find.byType(BalanceCard), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Novost 1'));
    await tester.pumpAndSettle();

    expect(find.byType(NewsDetailsScreen), findsOneWidget);
    expect(find.text('Tekst novosti 1.'), findsOneWidget);
  });

  testWidgets('bez novosti ostaje samo balans, bez tačaka', (tester) async {
    await pumpAt(tester, api([]), '/dashboard');

    expect(find.byType(BalanceCard), findsOneWidget);
    expect(find.byType(CarouselDots), findsNothing);
  });

  testWidgets('greška novosti ne ruši Početnu, a povlačenje ih ponovo traži', (tester) async {
    final fake = api([]);
    fake.routes['GET /news'] = (_) => json(500, {'message': 'Greška.'});
    await pumpAt(tester, fake, '/dashboard');

    expect(find.byType(BalanceCard), findsOneWidget);
    expect(find.byType(CarouselDots), findsNothing);

    fake.routes['GET /news'] = (_) => json(200, page([_news(1)]));
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(slide(1), findsOneWidget);
  });

  testWidgets('skrol do dna i nazad ne traži novosti ponovo', (tester) async {
    final fake = api([_news(1)]);
    await pumpAt(tester, fake, '/dashboard');

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();

    expect(fake.sent('GET', '/news'), hasLength(1));
  });
}
