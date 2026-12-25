import 'package:torvin_core/torvin_core.dart';

/// Central route names used across the app.
abstract final class AppRoutes {
  static const String root = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String verifyEmail = '/verify-email';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String dashboard = '/dashboard';
  static const String cards = '/cards';
  static const String newCard = '/cards/new';
  static const String transactions = '/transactions';
  static const String newTransaction = '/transactions/new';
  static const String transactionSent = '/transactions/sent';
  static const String scanCode = '/scan';
  static const String favorites = '/favorites';
  static const String moneyRequests = '/money-requests';
  static const String newMoneyRequest = '/money-requests/new';
  static const String standingOrders = '/standing-orders';
  static const String newStandingOrder = '/standing-orders/new';
  static const String savings = '/savings';
  static const String newSavingsGoal = '/savings/new';
  static const String budget = '/budget';
  static const String notifications = '/notifications';
  static const String assistant = '/assistant';
  static const String faq = '/assistant/faq';
  static const String statement = '/statement';
  static const String profile = '/profile';

  static String newsDetails(int id) => '/notifications/news/$id';
  static String cardDetails(int id) => '/cards/$id';
  static String activateCard(int id) => '/cards/$id/activate';
  static String receiveCode(int id) => '/cards/$id/receive';
  static String transactionDetails(int id) => '/transactions/$id';
  static String moneyRequestDetails(int id) => '/money-requests/$id';
  static String standingOrderDetails(int id) => '/standing-orders/$id';
  static String editStandingOrder(int id) => '/standing-orders/$id/edit';
  static String savingsGoalDetails(int id) => '/savings/$id';
  static String editSavingsGoal(int id) => '/savings/$id/edit';

  /// Novi budžet za mjesec izabran na listi (`?month=2026-12`).
  static String newBudget(int year, int month) => '/budget/new?month=${DateFormatter.apiMonth(year, month)}';
  static String editBudget(int id) => '/budget/$id/edit';

  /// Rute dostupne bez prijave: cijeli tok prijave, registracije i reseta lozinke.
  static const Set<String> publicRoutes = {login, register, verifyEmail, forgotPassword, resetPassword};
}

/// Šta korak s kodom (potvrda emaila, reset lozinke) dobija od prethodnog ekrana.
class EmailStep {
  const EmailStep({this.email, this.notice});

  final String? email;
  final String? notice;
}
