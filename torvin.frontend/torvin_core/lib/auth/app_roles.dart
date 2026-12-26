/// Uloge kako ih šalje server (`AppRoles` na backendu).
abstract final class AppRoles {
  static const String admin = 'Admin';
  static const String user = 'User';
  static const String systemAdmin = 'SystemAdmin';

  /// Šta uloga smije, za pregled u šifarnicima. Server čuva samo naziv, jer su prava vezana za kod.
  static String? description(String role) => switch (role) {
    admin => 'Administrator: vodi korisnike, kartice i promet kroz desktop aplikaciju.',
    user => 'Korisnik novčanika: koristi mobilnu aplikaciju i vidi samo svoje podatke.',
    systemAdmin => 'Administrator sistema: sve što i administrator, i vodi administratore.',
    _ => null,
  };
}
