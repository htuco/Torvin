import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_auth_frame.dart';

/// Prijava za administratore (`dizajn-admin-auth`, task 75).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final String? _notice = ref.read(sessionNoticeProvider).consume();

  @override
  Widget build(BuildContext context) {
    return AdminAuthFrame(
      title: 'Prijava',
      subtitle: 'Unesite podatke administratorskog računa.',
      child: LoginForm(
        app: ClientApp.desktop,
        notice: _notice,
        loginHint: 'npr. admin@torvin.ba',
        passwordHint: 'Vaša lozinka',
        fieldGap: AdminAuthStyle.fieldGap,
        // Dugme je 6 dalje od polja nego polja međusobno
        submitGap: AdminAuthStyle.fieldGap + 6,
        topGap: 0,
        passwordIconSize: AdminAuthStyle.eyeIconSize,
        submitIcon: LucideIcons.arrowRight,
        clearPasswordOnError: true,
        // Tekst iz dizajna je samo za pogrešne podatke. Zaključan račun ili nedostupan server kažu svoj razlog
        errorBuilder: (error) => LoginForm.isWrongCredentials(error)
            ? const AdminAuthError(
                title: 'Pogrešni podaci za prijavu.',
                'Provjerite korisničko ime i lozinku.',
              )
            : AdminAuthError(error.message),
      ),
    );
  }
}
