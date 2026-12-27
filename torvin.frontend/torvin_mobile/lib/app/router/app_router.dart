import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../features/assistant/presentation/assistant_screen.dart';
import '../../features/assistant/presentation/faq_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/cards/presentation/activate_card_screen.dart';
import '../../features/cards/presentation/add_card_screen.dart';
import '../../features/cards/presentation/card_details_screen.dart';
import '../../features/cards/presentation/card_opening.dart';
import '../../features/cards/presentation/cards_screen.dart';
import '../../features/cards/presentation/receive_code_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/money_requests/presentation/money_request_details_screen.dart';
import '../../features/money_requests/presentation/money_requests_screen.dart';
import '../../features/money_requests/presentation/new_money_request_screen.dart';
import '../../features/news/presentation/news_details_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/recipients/data/recipient_models.dart';
import '../../features/recipients/presentation/favorites_screen.dart';
import '../../features/recipients/presentation/scan_code_screen.dart';
import '../../features/budget/data/budget_providers.dart';
import '../../features/statements/presentation/statement_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/budget/presentation/budget_form_screen.dart';
import '../../features/budget/presentation/budget_screen.dart';
import '../../features/savings/presentation/savings_goal_details_screen.dart';
import '../../features/savings/presentation/savings_goal_form_screen.dart';
import '../../features/savings/presentation/savings_screen.dart';
import '../../features/standing_orders/presentation/standing_order_details_screen.dart';
import '../../features/standing_orders/presentation/standing_order_form_screen.dart';
import '../../features/standing_orders/presentation/standing_orders_screen.dart';
import '../../features/transactions/presentation/new_transaction_screen.dart';
import '../../features/transactions/presentation/transaction_details_screen.dart';
import '../../features/transactions/presentation/transaction_sent_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../shell/main_shell.dart';
import '../shell/tab_menu_observer.dart';
import 'app_routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final rootKey = GlobalKey<NavigatorState>();
  final openMenu = ValueNotifier<Route<dynamic>?>(null);
  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: AppRoutes.root,
    redirect: (_, state) => authRedirect(
      auth: ref.read(authControllerProvider),
      location: state.matchedLocation,
      publicRoutes: AppRoutes.publicRoutes,
      splash: AppRoutes.root,
      login: AppRoutes.login,
      home: AppRoutes.dashboard,
    ),
    routes: [
      GoRoute(path: AppRoutes.root, builder: (_, _) => const SplashPage()),
      GoRoute(path: AppRoutes.login, builder: (_, state) => LoginScreen(notice: state.extra as String?)),
      GoRoute(path: AppRoutes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (_, state) => VerifyEmailScreen(step: state.extra as EmailStep? ?? const EmailStep()),
      ),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (_, state) => ResetPasswordScreen(step: state.extra as EmailStep? ?? const EmailStep()),
      ),
      // Slanje novca (kao i dodavanje kartice, niže) ide preko cijelog ekrana, bez docka. Stoji prije okvira, da "new"
      // ne pročita ruta ":id" iz taba
      GoRoute(
        path: AppRoutes.newTransaction,
        builder: (_, state) => NewTransactionScreen(recipient: state.extra as Recipient?),
      ),
      // Potvrda dobija poslanu transakciju od forme. Bez nje (npr. otvorena adresa) nema šta prikazati
      GoRoute(
        path: AppRoutes.transactionSent,
        builder: (context, state) => switch (state.extra) {
          final TransactionResponse transaction => TransactionSentScreen(transaction: transaction),
          _ => NotFoundPage(onBack: () => context.go(AppRoutes.root)),
        },
      ),
      // Prijavljen korisnik: četiri taba donje trake. Ekran otvoren kroz push ostaje u tabu iz kojeg je otvoren
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) => MainShell(navigationShell: navigationShell, openMenu: openMenu),
        branches: [
          StatefulShellBranch(observers: [TabMenuObserver(openMenu)], routes: [
            GoRoute(path: AppRoutes.dashboard, builder: (_, _) => const DashboardScreen()),
            GoRoute(path: AppRoutes.favorites, builder: (_, _) => const FavoritesScreen()),
            GoRoute(path: AppRoutes.assistant, builder: (_, _) => const AssistantScreen()),
            GoRoute(path: AppRoutes.faq, builder: (_, _) => const FaqScreen()),
            GoRoute(path: AppRoutes.statement, builder: (_, _) => const StatementScreen()),
            GoRoute(path: AppRoutes.profile, builder: (_, _) => const ProfileScreen()),
            GoRoute(
              path: AppRoutes.moneyRequests,
              builder: (_, _) => const MoneyRequestsScreen(),
              routes: [
                // "new" je prije ":id", da se ne pročita kao ID zahtjeva
                GoRoute(
                  path: 'new',
                  builder: (_, state) => NewMoneyRequestScreen(payer: state.extra as Recipient?),
                ),
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      _withId(context, state, (id) => MoneyRequestDetailsScreen(requestId: id)),
                ),
              ],
            ),
            GoRoute(
              path: AppRoutes.standingOrders,
              builder: (_, _) => const StandingOrdersScreen(),
              routes: [
                // "new" je prije ":id", da se ne pročita kao ID naloga
                GoRoute(path: 'new', builder: (_, _) => const StandingOrderFormScreen()),
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      _withId(context, state, (id) => StandingOrderDetailsScreen(orderId: id)),
                  routes: [
                    GoRoute(
                      path: 'edit',
                      builder: (context, state) =>
                          _withId(context, state, (id) => StandingOrderFormScreen(orderId: id)),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: AppRoutes.savings,
              builder: (_, _) => const SavingsScreen(),
              routes: [
                // "new" je prije ":id", da se ne pročita kao ID cilja
                GoRoute(path: 'new', builder: (_, _) => const SavingsGoalFormScreen()),
                GoRoute(
                  path: ':id',
                  builder: (context, state) => _withId(context, state, (id) => SavingsGoalDetailsScreen(goalId: id)),
                  routes: [
                    GoRoute(
                      path: 'edit',
                      builder: (context, state) => _withId(context, state, (id) => SavingsGoalFormScreen(goalId: id)),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: AppRoutes.budget,
              builder: (_, _) => const BudgetScreen(),
              routes: [
                GoRoute(
                  path: 'new',
                  builder: (_, state) => BudgetFormScreen(month: _budgetMonth(state.uri.queryParameters['month'])),
                ),
                GoRoute(
                  path: ':id/edit',
                  builder: (context, state) => _withId(context, state, (id) => BudgetFormScreen(budgetId: id)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(observers: [TabMenuObserver(openMenu)], routes: [
            GoRoute(
              path: AppRoutes.cards,
              builder: (_, _) => const CardsScreen(),
              routes: [
                // "new" je prije ":id", da se ne pročita kao ID kartice. Dodavanje i aktivacija idu preko cijelog ekrana
                GoRoute(path: 'new', parentNavigatorKey: rootKey, builder: (_, _) => const AddCardScreen()),
                GoRoute(
                  path: ':id',
                  // Kartica otvorena iz snopa ili s Početne uleti u detalje, a ostali ulazi imaju običan prelaz
                  pageBuilder: (context, state) {
                    final opened = state.extra is OpenedCard ? state.extra! as OpenedCard : null;
                    final screen = _withId(context, state, (id) => CardDetailsScreen(cardId: id, opened: opened));
                    return opened?.from == null
                        ? MaterialPage(key: state.pageKey, name: state.name, child: screen)
                        : CardDetailsPage(key: state.pageKey, name: state.name, child: screen);
                  },
                  routes: [
                    GoRoute(
                      path: 'activate',
                      parentNavigatorKey: rootKey,
                      builder: (context, state) => _withId(context, state, (id) => ActivateCardScreen(cardId: id)),
                    ),
                    GoRoute(
                      path: 'receive',
                      builder: (context, state) => _withId(context, state, (id) => ReceiveCodeScreen(cardId: id)),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(observers: [TabMenuObserver(openMenu)], routes: [
            GoRoute(path: AppRoutes.transactions, builder: (_, _) => const TransactionsScreen()),
            GoRoute(
              path: '${AppRoutes.transactions}/:id',
              builder: (context, state) => _withId(context, state, (id) => TransactionDetailsScreen(transactionId: id)),
            ),
          ]),
          StatefulShellBranch(observers: [TabMenuObserver(openMenu)], routes: [
            GoRoute(
              path: AppRoutes.notifications,
              builder: (_, _) => const NotificationsScreen(),
              routes: [
                GoRoute(
                  path: 'news/:id',
                  builder: (context, state) => _withId(context, state, (id) => NewsDetailsScreen(newsId: id)),
                ),
              ],
            ),
          ]),
        ],
      ),
      // Van taba, pa kamera ide preko cijelog ekrana, bez docka
      GoRoute(path: AppRoutes.scanCode, builder: (_, _) => const ScanCodeScreen()),
    ],
    errorBuilder: (context, _) => NotFoundPage(onBack: () => context.go(AppRoutes.root)),
  );

  // Prijava, odjava i istekla sesija mijenjaju auth stanje, pa router ponovo provjeri redirect
  ref.listen(authControllerProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  ref.onDispose(openMenu.dispose);
  return router;
});

/// Ekran zapisa iz rute s `:id` (kartica, transakcija, zahtjev za novac). ID koji nije broj je nepostojeća stranica.
Widget _withId(BuildContext context, GoRouterState state, Widget Function(int id) screen) {
  final id = int.tryParse(state.pathParameters['id'] ?? '');
  return id == null ? NotFoundPage(onBack: () => context.go(AppRoutes.root)) : screen(id);
}

/// Mjesec iz `?month=2026-12`; bez njega ili s neispravnim je tekući mjesec, a server provjerava godinu i mjesec.
BudgetMonth _budgetMonth(String? value) {
  final match = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])$').firstMatch(value ?? '');
  final now = DateTime.now();
  return match == null
      ? (year: now.year, month: now.month)
      : (year: int.parse(match.group(1)!), month: int.parse(match.group(2)!));
}
