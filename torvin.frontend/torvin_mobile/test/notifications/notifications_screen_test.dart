import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/notifications/data/notification_providers.dart';
import 'package:torvin_mobile/features/notifications/data/notification_response.dart';
import 'package:torvin_mobile/features/notifications/presentation/notification_target.dart';

import '../standing_orders/standing_order_details_screen_test.dart' show standingOrderJson;
import '../support/fake_api.dart';

Map<String, dynamic> notificationJson({
  int id = 11,
  String type = 'TransactionReceived',
  String title = 'Primljena uplata',
  String message = 'Primili ste 120,00 BAM. Pošiljalac: Marko Petrović.',
  bool isRead = false,
  int? relatedEntityId = 1,
}) => {
  'id': id,
  'type': type,
  'title': title,
  'message': message,
  'isRead': isRead,
  'readAt': isRead ? '2026-11-20T10:00:00Z' : null,
  'relatedEntityId': relatedEntityId,
  'createdAt': '2026-11-20T09:15:00Z',
};

void main() {
  FakeApi api({List<Map<String, dynamic>>? items, int unread = 1}) {
    var count = unread;
    return FakeApi({
      'GET /notifications': (req) => json(
        200,
        page([
          for (final item in items ?? [notificationJson()])
            if (req.url.queryParameters['unreadOnly'] != 'true' || item['isRead'] == false) item,
        ]),
      ),
      'GET /notifications/unread-count': (_) => json(200, {'count': count}),
      'POST /notifications/11/read': (_) {
        count = 0;
        return json(200, notificationJson(isRead: true));
      },
      'POST /notifications/read-all': (_) {
        count = 0;
        return http.Response('', 204);
      },
      'GET /transactions/1': (_) => json(200, transactionJson()),
      'GET /favorite-recipients': (_) => json(200, page([])),
      'GET /reversal-requests': (_) => json(200, page([])),
    });
  }

  /// Broj na tabu: krug u donjoj traci iznad ikone zvona.
  Finder badge(String text) => find.descendant(of: find.byType(Stack), matching: find.text(text));

  ButtonStyleButton markAll(WidgetTester tester) => tester.widget<ButtonStyleButton>(
    find.ancestor(of: find.text('Označi sve'), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)),
  );

  testWidgets('broj nepročitanih stoji na tabu Obavijesti i nestaje kad padne na 0', (tester) async {
    final fake = api(unread: 3);
    final container = await pumpAt(tester, fake, '/dashboard');
    expect(badge('3'), findsOneWidget);

    fake.routes['GET /notifications/unread-count'] = (_) => json(200, {'count': 0});
    await container.read(notificationPollerProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(badge('3'), findsNothing);
    expect(badge('0'), findsNothing);
  });

  testWidgets('iznad 99 nepročitanih na tabu piše 99+', (tester) async {
    await pumpAt(tester, api(unread: 120), '/dashboard');
    expect(badge('99+'), findsOneWidget);
  });

  testWidgets('broj je krug 18 s prstenom 2 u boji trake, uz gornji desni ugao ikone', (tester) async {
    await pumpAt(tester, api(unread: 3), '/dashboard');

    final circle = find.ancestor(of: badge('3'), matching: find.byType(Container)).first;
    // Testni font je kvadratni (znak 11), pa je s paddingom 5 širina 21; s Interom je broj uži od 8 i ostaje 18
    expect(tester.getSize(circle), const Size(21, 18));
    final container = tester.widget<Container>(circle);
    final scheme = AppTheme.lightTheme.colorScheme;
    expect((container.decoration! as BoxDecoration).color, scheme.primary);
    expect(
      (container.foregroundDecoration! as BoxDecoration).border,
      Border.all(color: scheme.surfaceContainerLowest, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
    );
    final icon = tester.getRect(find.byIcon(LucideIcons.bell));
    expect(tester.getRect(circle).top - icon.top, -6);
    expect(tester.getRect(circle).right - icon.right, 9);
  });

  testWidgets('nepročitana obavijest ima podebljan naslov i tačku, a pročitana ne', (tester) async {
    await pumpAt(
      tester,
      api(
        items: [
          notificationJson(),
          notificationJson(id: 12, title: 'Zahtjev prihvaćen', type: 'MoneyRequest', isRead: true),
        ],
      ),
      '/notifications',
    );

    expect(tester.widget<Text>(find.text('Primljena uplata')).style?.fontWeight, FontWeight.w600);
    expect(tester.widget<Text>(find.text('Zahtjev prihvaćen')).style?.fontWeight, FontWeight.w500);
    final dots = find.byWidgetPredicate(
      (w) =>
          w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).shape == BoxShape.circle,
    );
    expect(dots, findsOneWidget);
  });

  testWidgets('primljena uplata ima zelenu kutiju ikone kao u historiji, a ostale vrste neutralnu', (tester) async {
    await pumpAt(
      tester,
      api(
        items: [
          notificationJson(),
          notificationJson(id: 12, title: 'Zahtjev prihvaćen', type: 'MoneyRequest', isRead: true),
        ],
      ),
      '/notifications',
    );

    Color boxOf(IconData icon) =>
        ((tester.widget<Container>(find.ancestor(of: find.byIcon(icon), matching: find.byType(Container)).first))
                    .decoration!
                as BoxDecoration)
            .color!;
    final colors = AppTheme.lightTheme.extension<TorvinColors>()!;
    expect(boxOf(LucideIcons.arrowDownLeft), colors.successTint);
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.arrowDownLeft)).color, colors.successText);
    expect(boxOf(LucideIcons.handCoins), AppTheme.lightTheme.colorScheme.surfaceContainerHigh);
  });

  testWidgets('dodir na nepročitanu označi je pročitanom, skine broj s taba i otvori transakciju', (tester) async {
    final fake = api();
    await pumpAt(tester, fake, '/notifications');
    expect(badge('1'), findsOneWidget);

    await tester.tap(find.text('Primljena uplata'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/notifications/11/read'), hasLength(1));
    expect(find.text('Detalji transakcije'), findsOneWidget);
    expect(badge('1'), findsNothing);
  });

  testWidgets('dva brza dodira označe i otvore obavijest samo jednom', (tester) async {
    const delay = Duration(milliseconds: 300);
    final fake = FakeApi(api().routes, delay: delay);
    await pumpAt(tester, fake, '/notifications', settle: false);
    await tester.pumpAndSettle(delay);

    await tester.tap(find.text('Primljena uplata'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Primljena uplata'));
    await tester.pumpAndSettle(delay);
    await tester.pumpAndSettle(delay);

    expect(fake.sent('POST', '/notifications/11/read'), hasLength(1));
    expect(fake.sent('GET', '/transactions/1'), hasLength(1));
  });

  testWidgets('poništena transakcija nema svoj ekran, pa se samo označi pročitanom', (tester) async {
    final fake = api(
      items: [notificationJson(type: 'TransactionReversed', title: 'Poništenje odobreno', relatedEntityId: 3)],
    );
    await pumpAt(tester, fake, '/notifications');

    await tester.tap(find.text('Poništenje odobreno'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/notifications/11/read'), hasLength(1));
    expect(find.text('Detalji transakcije'), findsNothing);
    // Lista se učita iznova poslije označavanja
    expect(fake.sent('GET', '/notifications'), hasLength(2));
  });

  testWidgets('"Označi sve" šalje read-all i skida broj, a bez nepročitanih je sivo', (tester) async {
    final fake = api(unread: 2);
    await pumpAt(tester, fake, '/notifications');
    expect(markAll(tester).onPressed, isNotNull);

    await tester.tap(find.text('Označi sve'));
    await tester.pumpAndSettle();

    expect(fake.sent('POST', '/notifications/read-all'), hasLength(1));
    expect(find.text('Sve obavijesti su označene kao pročitane.'), findsOneWidget);
    expect(badge('2'), findsNothing);
    expect(markAll(tester).onPressed, isNull);
  });

  testWidgets('čip "Nepročitane" traži samo nepročitane, a bez njih nudi prikaz svih', (tester) async {
    final fake = api(items: [notificationJson(isRead: true)], unread: 0);
    await pumpAt(tester, fake, '/notifications');

    await tester.tap(find.text('Nepročitane'));
    await tester.pumpAndSettle();

    final query = fake.sent('GET', '/notifications').last.url.queryParameters;
    expect(query['unreadOnly'], 'true');
    expect(query['page'], '1');
    expect(query['pageSize'], '${PagedNotifier.pageSize}');
    expect(find.text('Nema nepročitanih obavijesti'), findsOneWidget);

    await tester.tap(find.text('Prikaži sve'));
    await tester.pumpAndSettle();
    expect(find.text('Primljena uplata'), findsOneWidget);
  });

  testWidgets('pretraga ide na server uz filter nepročitanih, a "Ukloni filtere" vraća sve', (tester) async {
    final fake = api();
    fake.routes['GET /notifications'] = (request) =>
        json(200, page([if (request.url.queryParameters['fts'] == null) notificationJson()]));
    await pumpAt(tester, fake, '/notifications');
    await tester.tap(find.text('Nepročitane'));
    await tester.enterText(find.byType(TextField), ' kartica ');
    await tester.pumpAndSettle(const Duration(milliseconds: 350));

    final query = fake.sent('GET', '/notifications').last.url.queryParameters;
    expect(query['fts'], 'kartica');
    expect(query['unreadOnly'], 'true');
    expect(find.text('Nema rezultata'), findsOneWidget);

    await tester.tap(find.text('Ukloni filtere'));
    await tester.pumpAndSettle();
    expect(find.text('Primljena uplata'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(fake.sent('GET', '/notifications').last.url.queryParameters.containsKey('unreadOnly'), isFalse);
  });

  testWidgets('tekst upisan neposredno prije prelaska na Novosti važi i poslije povratka', (tester) async {
    final fake = api();
    fake.routes['GET /news'] = (_) => json(200, page([]));
    await pumpAt(tester, fake, '/notifications');
    await tester.enterText(find.byType(TextField), 'uplata');
    await tester.tap(find.text('Novosti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notifikacije'));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'uplata');
    expect(fake.sent('GET', '/notifications').last.url.queryParameters['fts'], 'uplata');
  });

  testWidgets('"Ukloni filtere" otkazuje i pretragu koja još čeka', (tester) async {
    final fake = api();
    fake.routes['GET /notifications'] = (request) =>
        json(200, page([if (request.url.queryParameters['fts'] == null) notificationJson()]));
    await pumpAt(tester, fake, '/notifications');
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField), 'xyza');
    await tester.tap(find.text('Ukloni filtere'));
    await tester.pumpAndSettle(const Duration(milliseconds: 350));

    expect(find.text('Primljena uplata'), findsOneWidget);
    expect(fake.sent('GET', '/notifications').any((r) => r.url.queryParameters['fts'] == 'xyza'), isFalse);
  });

  testWidgets('kad polling javi novu obavijest, otvorena lista se učita iznova', (tester) async {
    final fake = api(unread: 1);
    final container = await pumpAt(tester, fake, '/notifications');
    expect(fake.sent('GET', '/notifications'), hasLength(1));

    fake.routes['GET /notifications/unread-count'] = (_) => json(200, {'count': 2});
    await container.read(notificationPollerProvider.notifier).refresh();
    await tester.pumpAndSettle();

    expect(fake.sent('GET', '/notifications'), hasLength(2));
    expect(badge('2'), findsOneWidget);
  });

  testWidgets('prazna lista puni ekran', (tester) async {
    await pumpAt(tester, api(items: []), '/notifications');
    expect(find.text('Još nema obavijesti'), findsOneWidget);
  });

  testWidgets('greška puni ekran porukom backenda', (tester) async {
    final failing = api();
    failing.routes['GET /notifications'] = (_) => json(500, {'message': 'Servis trenutno nije dostupan.'});
    await pumpAt(tester, failing, '/notifications');
    expect(find.text('Obavijesti se nisu učitale'), findsOneWidget);
    expect(find.text('Servis trenutno nije dostupan.'), findsOneWidget);
  });

  test('dodir vodi na ekran po vrsti obavijesti, a bez zapisa nigdje', () {
    NotificationResponse of(String type, {int? id = 5}) =>
        NotificationResponse.fromJson(notificationJson(type: type, relatedEntityId: id));

    expect(notificationRoute(of('TransactionReceived')), '/transactions/5');
    expect(notificationRoute(of('TransactionSent')), '/transactions/5');
    expect(notificationRoute(of('Anomaly')), '/transactions/5');
    expect(notificationRoute(of('MoneyRequest')), '/money-requests/5');
    expect(notificationRoute(of('BudgetWarning')), '/budget');
    expect(notificationRoute(of('CardBlocked')), '/cards/5');
    expect(notificationRoute(of('CardStatusChanged')), '/cards/5');
    expect(notificationRoute(of('TransactionReversed')), isNull);
    expect(notificationRoute(of('System')), '/notifications/news/5');
    expect(notificationRoute(of('TransactionReceived', id: null)), isNull);
  });

  testWidgets('obavijest trajnog naloga ima ikonu naloga i vodi na njegove detalje', (tester) async {
    final fake = api(
      items: [
        notificationJson(
          type: 'StandingOrderExecuted',
          title: 'Trajni nalog izvršen',
          message: 'Plaćeno 350,00 BAM. Primalac: Marko Petrović.',
          relatedEntityId: 9,
        ),
      ],
    );
    fake.routes['GET /standing-orders/9'] = (_) => json(200, standingOrderJson());
    fake.routes['GET /standing-orders/9/executions'] = (_) => json(200, page([]));
    await pumpAt(tester, fake, '/notifications');

    expect(find.byIcon(LucideIcons.repeat), findsOneWidget);
    await tester.tap(find.text('Trajni nalog izvršen'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Trajni nalog'), findsOneWidget);
  });
}
