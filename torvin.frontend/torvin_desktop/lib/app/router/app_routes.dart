/// Central route names used across the app.
abstract final class AppRoutes {
  static const String root = '/';
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String users = '/users';
  static const String cards = '/cards';
  static const String transactions = '/transactions';
  static const String reversals = '/reversals';
  static const String moneyRequests = '/money-requests';
  static const String standingOrders = '/standing-orders';
  static const String anomalies = '/anomalies';
  static const String referenceData = '/reference-data';
  static const String news = '/news';
  static const String reports = '/reports';
  static const String audit = '/audit';

  /// Samo za administratora sistema.
  static const String administrators = '/administrators';

  /// Obavezna promjena privremene lozinke, prije ulaska u aplikaciju.
  static const String passwordChange = '/change-password';

  /// Rute dostupne bez prijave. Desktop nema registraciju: administratore dodaje sistem.
  static const Set<String> publicRoutes = {login};
}
