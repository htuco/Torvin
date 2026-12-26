import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../features/administrators/presentation/administrators_screen.dart';
import '../../features/anomalies/presentation/anomalies_screen.dart';
import '../../features/audit/presentation/audit_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/password_change_screen.dart';
import '../../features/cards/presentation/cards_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/money_requests/presentation/money_requests_screen.dart';
import '../../features/news/presentation/news_screen.dart';
import '../../features/reference_data/presentation/reference_data_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/reversals/presentation/reversals_screen.dart';
import '../../features/standing_orders/presentation/standing_orders_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../../features/users/presentation/users_screen.dart';
import '../../shared/system_admin.dart';
import '../shell/admin_shell.dart';
import 'app_routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.root,
    redirect: (_, state) =>
        authRedirect(
          auth: ref.read(authControllerProvider),
          location: state.matchedLocation,
          publicRoutes: AppRoutes.publicRoutes,
          splash: AppRoutes.root,
          login: AppRoutes.login,
          home: AppRoutes.dashboard,
          passwordChange: AppRoutes.passwordChange,
        ) ??
        // Server bi običnom administratoru ionako vratio 403
        (state.matchedLocation == AppRoutes.administrators && !ref.read(isSystemAdminProvider)
            ? AppRoutes.dashboard
            : null),
    routes: [
      GoRoute(path: AppRoutes.root, builder: (_, _) => const SplashPage()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: AppRoutes.passwordChange, builder: (_, _) => const PasswordChangeScreen()),
      ShellRoute(
        // `uri` prati i ekran otvoren s drugog ekrana (`push`), pa je u meniju označen onaj koji se vidi
        builder: (context, state, child) {
          final shell = GoRouter.of(context).routerDelegate.currentConfiguration.matches.last;
          return AdminShell(
            location: state.uri.path,
            canGoBack: shell is ShellRouteMatch && shell.matches.length > 1,
            child: child,
          );
        },
        routes: [
          GoRoute(path: AppRoutes.dashboard, builder: (_, _) => const DashboardScreen()),
          GoRoute(path: AppRoutes.users, builder: (_, _) => const UsersScreen()),
          GoRoute(path: AppRoutes.cards, builder: (_, _) => const CardsScreen()),
          GoRoute(path: AppRoutes.transactions, builder: (_, _) => const TransactionsScreen()),
          GoRoute(path: AppRoutes.reversals, builder: (_, _) => const ReversalsScreen()),
          GoRoute(path: AppRoutes.moneyRequests, builder: (_, _) => const MoneyRequestsScreen()),
          GoRoute(path: AppRoutes.standingOrders, builder: (_, _) => const StandingOrdersScreen()),
          GoRoute(path: AppRoutes.anomalies, builder: (_, _) => const AnomaliesScreen()),
          GoRoute(path: AppRoutes.referenceData, builder: (_, _) => const ReferenceDataScreen()),
          GoRoute(path: AppRoutes.news, builder: (_, _) => const NewsScreen()),
          GoRoute(path: AppRoutes.reports, builder: (_, _) => const ReportsScreen()),
          GoRoute(path: AppRoutes.audit, builder: (_, _) => const AuditScreen()),
          GoRoute(path: AppRoutes.administrators, builder: (_, _) => const AdministratorsScreen()),
        ],
      ),
    ],
    errorBuilder: (context, _) => NotFoundPage(onBack: () => context.go(AppRoutes.root)),
  );

  // Prijava, odjava i istekla sesija mijenjaju auth stanje, pa router ponovo provjeri redirect
  ref.listen(authControllerProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});
