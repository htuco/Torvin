import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/app/router/app_router.dart';
import 'package:torvin_mobile/features/notifications/data/notification_providers.dart';
import 'package:torvin_mobile/main.dart';

/// Sesija u memoriji umjesto Keychaina i Credential Managera, kojih u testu nema.
class FakeSessionStorage implements SessionStorage {
  FakeSessionStorage(this.session);

  AuthSession? session;

  @override
  Future<AuthSession?> read() async => session;

  @override
  Future<void> write(AuthSession value) async => session = value;

  @override
  Future<void> clear() async => session = null;
}

/// Izbor teme u memoriji: aplikacija prati sistem.
class FakeThemeModeStorage implements ThemeModeStorage {
  @override
  Future<ThemeMode?> read() async => null;

  @override
  Future<void> write(ThemeMode value) async {}
}

/// API koji odgovara po "METODA /putanja" i bilježi svaki zahtjev. Ruta koja nije zadana vraća 404, da test
/// odmah pokaže poziv koji nije očekivao. Izuzetak je broj nepročitanih, koji traži donja traka na svakom ekranu: bez
/// zadane rute je 0.
class FakeApi {
  FakeApi(this.routes, {this.delay = Duration.zero});

  final Map<String, http.Response Function(http.Request request)> routes;
  final List<http.Request> requests = [];

  /// Koliko odgovor kasni, da test vidi ekran dok se podaci učitavaju (skeleton).
  final Duration delay;

  http.Client get client => MockClient((request) async {
        requests.add(request);
        // Tajmer samo kad je zakašnjenje zadato: test koji direktno čeka poziv (bez `pump`) ne pomjera testno vrijeme,
        // pa bi i tajmer od nula čekao zauvijek
        if (delay > Duration.zero) {
          await Future<void>.delayed(delay);
        }
        final key = '${request.method} ${request.url.path}';
        final handler = routes[key] ?? _defaults[key];
        return handler == null
            ? json(404, {'message': 'Ruta ${request.method} ${request.url.path} nije zadana u testu.'})
            : handler(request);
      });

  static final Map<String, http.Response Function(http.Request request)> _defaults = {
    'GET /notifications/unread-count': (_) => json(200, {'count': 0}),
    'GET /me': (_) => json(200, profileJson()),
    'GET /transaction-categories': (_) => json(200, page(transactionCategoriesJson)),
  };

  List<http.Request> sent(String method, String path) =>
      [for (final request in requests) if (request.method == method && request.url.path == path) request];
}

http.Response json(int statusCode, Object body) =>
    http.Response(jsonEncode(body), statusCode, headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> page(List<Map<String, dynamic>> items) =>
    {'items': items, 'totalCount': items.length, 'page': 1, 'pageSize': 20};

Map<String, dynamic> cardJson({
  int id = 7,
  String status = 'Active',
  String statusName = 'Aktivna',
  String? name = 'Glavna',
  String last4 = '4821',
  bool blockedByAdmin = false,
  String currency = 'BAM',
  double balance = 1245.0,
  bool isDefault = true,
}) =>
    {
      'id': id,
      'userId': 3,
      'userFirstName': 'Amra',
      'userLastName': 'Hodžić',
      'name': name,
      'cardTypeId': 1,
      'cardTypeName': 'Debitna',
      'cardStatusId': 2,
      'cardStatusCode': status,
      'cardStatusName': statusName,
      'currencyId': 1,
      'currencyCode': currency,
      'network': 'Visa',
      'last4Digits': last4,
      'expiresAt': '2029-08-31',
      'balance': balance,
      'isDefault': isDefault,
      'createdAt': '2026-11-20T09:15:00Z',
      'isBlockedByAdmin': blockedByAdmin,
    };

Map<String, dynamic> transactionJson({
  String direction = 'Sent',
  double amount = 120,
  String? note,
  String typeCode = 'Transfer',
  String typeName = 'Prenos',
  String statusCode = 'Completed',
  String statusName = 'Izvršena',
  String createdAt = '2026-11-20T09:15:00Z',
}) =>
    {
      'id': 1,
      'referenceNumber': 'TRV-261120-0001',
      'direction': direction,
      'amount': amount,
      'currencyCode': 'BAM',
      'transactionTypeCode': typeCode,
      'transactionTypeName': typeName,
      'transactionStatusCode': statusCode,
      'transactionStatusName': statusName,
      'transactionCategoryId': null,
      'transactionCategoryName': null,
      'note': note,
      'myCardId': 7,
      'myCardLast4Digits': '4821',
      'counterpartyUserId': 5,
      'counterpartyFirstName': 'Marko',
      'counterpartyLastName': 'Petrović',
      'counterpartyCardLast4Digits': '1234',
      'createdAt': createdAt,
    };

/// Red historije kartice s transakcijom (`GET /cards/{id}/movements`).
Map<String, dynamic> movementJson(Map<String, dynamic> transaction) => {'transaction': transaction, 'savings': null};

/// Red historije kartice sa štednjom. `goalId` je `null` za obrisan cilj.
Map<String, dynamic> savingsMovementJson({
  required int? goalId,
  required String goalName,
  required String type,
  required double amount,
}) => {
      'transaction': null,
      'savings': {
        'savingsGoalId': goalId,
        'goalName': goalName,
        'type': type,
        'amount': amount,
        'currencyCode': 'BAM',
        'createdAt': '2026-11-20T09:15:00Z',
      },
    };

Map<String, dynamic> recipientJson({int userId = 5, String firstName = 'Marko', String lastName = 'Petrović'}) => {
      'userId': userId,
      'firstName': firstName,
      'lastName': lastName,
      'username': '${firstName.toLowerCase()}.p',
    };

Map<String, dynamic> favoriteJson({int id = 3, int userId = 6, String? nickname = 'Cimerka'}) => {
      'id': id,
      'recipientUserId': userId,
      'firstName': 'Selma',
      'lastName': 'Hadžić',
      'username': 'selma',
      'nickname': nickname,
      'createdAt': '2026-09-01T10:00:00Z',
    };

Map<String, dynamic> balanceJson(String currencyCode, double total) => {'currencyCode': currencyCode, 'total': total};

/// Odgovor `GET /dashboard`. Bez argumenata je korisnik bez ijedne kartice i transakcije.
Map<String, dynamic> dashboardJson({
  List<Map<String, dynamic>> balances = const [],
  List<Map<String, dynamic>> cards = const [],
  List<Map<String, dynamic>> transactions = const [],
  Map<String, dynamic>? topSavingsGoal,
  Map<String, dynamic>? monthBudget,
}) =>
    {
      'balances': balances,
      'cards': cards,
      'recentTransactions': transactions,
      'topSavingsGoal': topSavingsGoal,
      'monthBudget': monthBudget,
    };

/// Budžet kategorije Hrana za mart 2026, blizu limita.
Map<String, dynamic> budgetJson({
  int id = 5,
  String category = 'Hrana',
  double limit = 500,
  double spent = 410,
  int percent = 82,
  String state = 'Near',
  int year = 2026,
  int month = 3,
}) =>
    {
      'id': id,
      'transactionCategoryId': 1,
      'transactionCategoryName': category,
      'currencyId': 1,
      'currencyCode': 'BAM',
      'year': year,
      'month': month,
      'limitAmount': limit,
      'spentAmount': spent,
      'remainingAmount': limit > spent ? limit - spent : 0,
      'percent': percent,
      'state': state,
    };

Map<String, dynamic> savingsGoalJson({
  int id = 3,
  String name = 'Auto',
  double target = 2000,
  double saved = 1240,
  int percent = 62,
  String? deadline,
  int? daysLeft,
  String? achievedAt,
}) =>
    {
      'id': id,
      'name': name,
      'targetAmount': target,
      'currentAmount': saved,
      'remainingAmount': target - saved,
      'percent': percent,
      'currencyId': 1,
      'currencyCode': 'BAM',
      'deadline': deadline,
      'daysLeft': daysLeft,
      'achievedAt': achievedAt,
      'createdAt': '2026-11-20T09:15:00Z',
    };

const List<Map<String, dynamic>> cardStatusesJson = [
  {'id': 1, 'code': 'Pending', 'name': 'Na čekanju'},
  {'id': 2, 'code': 'Active', 'name': 'Aktivna'},
  {'id': 3, 'code': 'Blocked', 'name': 'Blokirana'},
  {'id': 4, 'code': 'Lost', 'name': 'Izgubljena'},
  {'id': 5, 'code': 'Stolen', 'name': 'Ukradena'},
  {'id': 6, 'code': 'Closed', 'name': 'Zatvorena'},
  {'id': 7, 'code': 'Expired', 'name': 'Istekla'},
];

/// Pokrene cijelu aplikaciju s prijavljenim korisnikom i otvori `location` kroz pravi router. `overrides` mijenja
/// ono što se u testu ne može pokrenuti (npr. kamera).
Future<ProviderContainer> pumpAt(
  WidgetTester tester,
  FakeApi api,
  String location, {
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  // Visina telefona iz dizajna (844) umjesto testnih 600, jer donja traka uzima dio visine kao na telefonu. Širina
  // ostaje testna (800), jer je testni font (kvadratni znakovi) širi od Intera
  tester.view.physicalSize = const Size(800, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [
    sessionStorageProvider.overrideWithValue(FakeSessionStorage(AuthSession(
      token: 'token-123',
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      role: 'User',
      firstName: 'Amra',
      lastName: 'Hodžić',
    ))),
    themeModeStorageProvider.overrideWithValue(FakeThemeModeStorage()),
    httpClientProvider.overrideWithValue(api.client),
    notificationPollerProvider.overrideWith(OneShotNotificationPoller.new),
    ...overrides,
  ]);
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TorvinApp()));
  await tester.pumpAndSettle();
  container.read(routerProvider).go(location);
  // Bez čekanja ostaje ekran dok se podaci učitavaju (uz `FakeApi.delay`)
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Prvi kadar nove stranice je van ekrana (tada se mjere Hero prelazi), a vidi se tek drugi
    await tester.pump();
    await tester.pump();
  }
  return container;
}

/// Poller iz aplikacije bez tajmera od 30 s: broj pročita jednom pri prijavi, a `markRead` i `markAllRead` rade kao
/// pravi. Tajmer bi ostao živ na kraju svakog testa ekrana (provjera tajmera ide prije `addTearDown`), a sam polling
/// pokriva `notification_poller_test.dart`.
class OneShotNotificationPoller extends NotificationPoller {
  @override
  int build() {
    if (ref.watch(authControllerProvider).value != null) {
      Future.microtask(refresh);
    }
    return 0;
  }
}

/// Šifarnik kategorija transakcija (seed).
const List<Map<String, dynamic>> transactionCategoriesJson = [
  {'id': 1, 'name': 'Hrana', 'description': null},
  {'id': 4, 'name': 'Zabava', 'description': null},
];

Map<String, dynamic> profileJson({String firstName = 'Amra', String? phoneNumber, String? photoKey}) => {
      'firstName': firstName,
      'lastName': 'Hodžić',
      'username': 'amra',
      'email': 'amra@torvin.local',
      'phoneNumber': phoneNumber,
      'photoKey': photoKey,
    };
