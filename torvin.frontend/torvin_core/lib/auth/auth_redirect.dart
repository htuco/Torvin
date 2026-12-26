import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_session.dart';

/// Pravila preusmjeravanja koja dijele oba routera. Vraća rutu na koju treba ići, ili `null` za ostanak.
String? authRedirect({
  required AsyncValue<AuthSession?> auth,
  required String location,
  required Set<String> publicRoutes,
  required String splash,
  required String login,
  required String home,
  // Ekran obavezne promjene lozinke; dok je lozinka privremena, drugi se ne otvara
  String? passwordChange,
}) {
  // Dok se sesija čita iz skladišta, ne prikazuje se ni prijava ni zaštićeni ekran
  if (auth.isLoading && !auth.hasValue) {
    return location == splash ? null : splash;
  }

  final session = auth.value;
  if (session == null) {
    return publicRoutes.contains(location) ? null : login;
  }

  if (session.mustChangePassword && passwordChange != null) {
    return location == passwordChange ? null : passwordChange;
  }

  if (location == splash || location == passwordChange || publicRoutes.contains(location)) {
    return home;
  }

  return null;
}
