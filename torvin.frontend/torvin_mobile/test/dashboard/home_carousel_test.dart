import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/features/dashboard/presentation/balance_card.dart';
import 'package:torvin_mobile/features/dashboard/presentation/carousel_dots.dart';
import 'package:torvin_mobile/features/news/presentation/news_details_screen.dart';
import 'package:torvin_mobile/features/notifications/data/notification_providers.dart';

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

  Finder slide(int id) => find.byKey(ValueKey('news-slide-$id'), skipOffstage: false);

  testWidgets('novosti su strane iza balansa, visine kartice balansa, a tačke prate stranu', (tester) async {
    final fake = api([_news(1), _news(2), _news(3)]);
    await pumpAt(tester, fake, '/dashboard');

    expect(fake.sent('GET', '/news').single.url.queryParameters['pageSize'], '3');
    expect(tester.widget<CarouselDots>(find.byType(CarouselDots).first).count, 4);
    expect(tester.widget<CarouselDots>(find.byType(CarouselDots).first).current, 0);
    final balanceSize = tester.getSize(find.byType(BalanceCard));
    // Strana je cijela slika, visine kartice balansa
    expect(tester.getSize(slide(1)).height, balanceSize.height);

    await tester.fling(find.byType(BalanceCard), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(tester.widget<CarouselDots>(find.byType(CarouselDots).first).current, 1);
    expect(slide(1).hitTestable(), findsOneWidget);
  });

  group('listanje samo od sebe', () {
    int current(WidgetTester tester) => tester.widget<CarouselDots>(find.byType(CarouselDots).first).current;

    // `flutter_test_config` isključuje kretanje, pa ga ovi testovi vraćaju. Poslije testa tajmer mora stati
    void allowMotion(WidgetTester tester) => tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();

    Future<void> openHome(WidgetTester tester, List<Map<String, dynamic>> news) async {
      await pumpAt(tester, api(news), '/dashboard');
      allowMotion(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> wait(WidgetTester tester, Duration time) async {
      await tester.pump(time);
      await tester.pump(AppConstants.homeSlideDuration);
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

    testWidgets('svakih 10 s sljedeća strana, a poslije zadnje balans', (tester) async {
      await openHome(tester, [_news(1)]);
      await tester.pump(const Duration(seconds: 9));
      expect(current(tester), 0);

      await wait(tester, const Duration(seconds: 1));
      expect(current(tester), 1);
      await wait(tester, AppConstants.homeSlideInterval);
      expect(current(tester), 0);
      await close(tester);
    });

    testWidgets('dodir počinje odbrojavanje ispočetka', (tester) async {
      await openHome(tester, [_news(1)]);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.text('Ukupan balans'), warnIfMissed: false);
      await wait(tester, const Duration(seconds: 8));
      expect(current(tester), 0);

      await wait(tester, const Duration(seconds: 2));
      expect(current(tester), 1);
      await close(tester);
    });

    testWidgets('stoji dok je otvoren drugi tab i dok je aplikacija u pozadini', (tester) async {
      await openHome(tester, [_news(1)]);
      final router = ProviderScope.containerOf(tester.element(find.byType(BalanceCard))).read(routerProvider);
      router.go('/notifications');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 30));
      router.go('/dashboard');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(current(tester), 0);

      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 30));
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(current(tester), 0);
      await wait(tester, AppConstants.homeSlideInterval);
      expect(current(tester), 1);
      await close(tester);
    });

    testWidgets('uz isključeno kretanje se ne lista', (tester) async {
      await pumpAt(tester, api([_news(1)]), '/dashboard');
      await tester.pump(const Duration(seconds: 30));
      expect(current(tester), 0);
    });

    testWidgets('sam balans nema šta listati', (tester) async {
      await openHome(tester, []);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
      expect(find.byType(CarouselDots), findsNothing);
      await close(tester);
    });
  });

  testWidgets('na telefonu su balans i novost 16:9, pa se slika ne odsijeca', (tester) async {
    await pumpAt(tester, api([_news(1)]), '/dashboard');
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    final balance = tester.getSize(find.byType(BalanceCard));
    expect(balance.width / balance.height, closeTo(16 / 9, 0.01));
    expect(tester.getSize(slide(1)), balance);
  });

  testWidgets('dodir na novost otvara detalje', (tester) async {
    await pumpAt(tester, api([_news(1)]), '/dashboard');
    await tester.fling(find.byType(BalanceCard), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    await tester.tap(slide(1));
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

  testWidgets('promjena širine ostavi karusel na istoj strani', (tester) async {
    await pumpAt(tester, api([_news(1)]), '/dashboard');
    await tester.fling(find.byType(BalanceCard), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(500, 844);
    await tester.pumpAndSettle();

    // Strana je najviše široka kao kartica i centrirana
    expect(tester.getTopLeft(slide(1)).dx, (500 - AppConstants.cardFaceMaxWidth) / 2);
  });

  testWidgets('povlačenje ponovo traži sliku koja se nije učitala', (tester) async {
    final fake = api([_news(1)]);
    await pumpAt(tester, fake, '/dashboard');
    expect(fake.sent('GET', '/news/1/image'), hasLength(1));

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(fake.sent('GET', '/news/1/image'), hasLength(2));
  });

  testWidgets('nova obavijest osvježi novosti u karuselu', (tester) async {
    var unread = 0;
    final fake = api([]);
    fake.routes['GET /notifications/unread-count'] = (_) => json(200, {'count': unread});
    await pumpAt(tester, fake, '/dashboard');
    expect(slide(1), findsNothing);

    unread = 1;
    fake.routes['GET /news'] = (_) => json(200, page([_news(1)]));
    final container = ProviderScope.containerOf(tester.element(find.byType(BalanceCard)));
    await container.read(notificationPollerProvider.notifier).refresh();
    await tester.pumpAndSettle();

    expect(slide(1), findsOneWidget);
  });
}
