import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import 'widgets/auth_hero.dart';
import 'widgets/auth_parts.dart';
import 'widgets/auth_scaffold.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.notice});

  /// Poruka prethodnog koraka (verifikacija, reset). Bez nje se prikaže poruka o isteku prijave, ako postoji.
  final String? notice;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final String? _notice = widget.notice ?? ref.read(sessionNoticeProvider).consume();

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      hero: const AuthHero.login(),
      title: 'Prijava',
      subtitle: 'Prijavite se u Torvin novčanik.',
      largeTitle: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: LoginForm(
          app: ClientApp.mobile,
          notice: _notice,
          loginHint: 'amra_h ili ime@domena.ba',
          passwordHint: 'Unesite lozinku',
          passwordIconSize: AppConstants.listIconSize,
          passwordLabelAction: AuthTextLink(
            label: 'Zaboravljena lozinka?',
            compact: true,
            onPressed: () => context.push(AppRoutes.forgotPassword),
          ),
          errorBuilder: (error) => AuthErrorBox(error.message),
          pinActions: true,
          links: [
            AuthTonalButton(
              label: 'Nemate račun? Registrujte se',
              onPressed: () => context.push(AppRoutes.register),
            ),
            const SizedBox(height: AppConstants.spacingRow),
            AuthLinkRow(
              label: 'Imam kod za potvrdu emaila',
              icon: LucideIcons.mail,
              onPressed: () => context.push(AppRoutes.verifyEmail),
            ),
          ],
        ),
      ),
    );
  }
}
