/// Central route names used across the app.
abstract final class AppRoutes {
  static const String root = '/';
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String users = '/users';
  static const String cards = '/cards';
  static const String transactions = '/transactions';
  static const String reversals = '/reversals';

  /// Rute dostupne bez prijave. Desktop nema registraciju: administratore dodaje sistem.
  static const Set<String> publicRoutes = {login};
}
