import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import 'widgets/auth_hero.dart';
import 'widgets/auth_parts.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/auth_theme.dart';
import 'widgets/step_progress.dart';

/// Četvrti korak registracije: nalog je napravljen, ostaje kod iz emaila. Email se više ne mijenja, pa Nazad vodi na
/// prijavu.
class RegistrationVerifyStep extends ConsumerStatefulWidget {
  const RegistrationVerifyStep({super.key, required this.email});

  final String email;

  @override
  ConsumerState<RegistrationVerifyStep> createState() => _RegistrationVerifyStepState();
}

class _RegistrationVerifyStepState extends ConsumerState<RegistrationVerifyStep>
    with ApiFormState<RegistrationVerifyStep> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() => submit(() async {
        await ref.read(authRepositoryProvider).verifyEmail(email: widget.email, code: _code.text.trim());
        if (mounted) {
          context.go(AppRoutes.login, extra: 'Račun je verifikovan. Prijavite se.');
        }
      });

  Future<bool> _resend() async {
    setState(() => apiError = null);
    try {
      await ref.read(authRepositoryProvider).resendVerification(email: widget.email);
      return true;
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => apiError = error);
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      hero: AuthHero.icon(icon: LucideIcons300.mail, onBack: () => context.go(AppRoutes.login)),
      header: const StepProgress(4),
      title: 'Provjerite email',
      subtitle: 'Poslali smo 6-cifreni kod na ',
      subtitleSpans: [
        TextSpan(
          text: widget.email,
          style: TextStyle(fontWeight: FontWeight.w600, color: AppTheme.lightScheme().onSurface),
        ),
        const TextSpan(text: '.'),
      ],
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppConstants.spacingLG),
            OtpField(
              controller: _code,
              label: 'Kod za potvrdu',
              large: true,
              textInputAction: TextInputAction.done,
              onChanged: clearServerError,
              onFieldSubmitted: (_) => _submit(),
              // Bez validatora: polje prima samo cifre, a "Potvrdi" čeka svih šest, pa greška dok se kuca nema smisla
              forceErrorText: serverError('code'),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            ResendCodeRow(startsWaiting: true, onResend: _resend),
            const SizedBox(height: AppConstants.spacingSM),
            FormErrorText(apiError?.message),
            const Spacer(),
            const SizedBox(height: AppConstants.spacingLG),
            ValueListenableBuilder(
              valueListenable: _code,
              builder: (context, code, _) => SubmitButton(
                label: 'Potvrdi',
                busy: busy,
                onPressed: code.text.length == OtpField.length ? _submit : null,
              ),
            ),
            const SizedBox(height: AppConstants.spacingRow),
            const _SpamHint(),
          ],
        ),
      ),
    );
  }
}

class _SpamHint extends StatelessWidget {
  const _SpamHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AuthStyle.linkRowHeight),
      child: Center(
        child: Text(
          'Ne vidite poruku? Provjerite Spam folder.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
