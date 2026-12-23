import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import 'widgets/auth_hero.dart';
import 'widgets/auth_parts.dart';
import 'widgets/auth_scaffold.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.step});

  final EmailStep step;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen>
    with ApiFormState<ResetPasswordScreen> {
  late final _email = TextEditingController(text: widget.step.email);
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    for (final controller in [_email, _code, _newPassword, _confirmPassword]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() => submit(() async {
        await ref.read(authRepositoryProvider).resetPassword(
              email: _email.text.trim(),
              code: _code.text.trim(),
              newPassword: _newPassword.text,
              confirmPassword: _confirmPassword.text,
            );
        if (mounted) {
          context.go(AppRoutes.login, extra: 'Lozinka je promijenjena. Prijavite se novom lozinkom.');
        }
      });

  @override
  Widget build(BuildContext context) {
    final notice = widget.step.notice;

    return AuthScaffold(
      hero: AuthHero.icon(icon: LucideIcons300.lockKeyhole, onBack: () => context.go(AppRoutes.login)),
      title: 'Nova lozinka',
      subtitle: 'Unesite kod iz emaila i novu lozinku.',
      // Builder: tekstovi forme uzimaju auth temu, a ne temu aplikacije
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          return Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppConstants.spacingLG),
            if (notice != null) ...[
              Text(notice, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
              const SizedBox(height: AppConstants.spacingMD),
            ],
            TorvinTextField(
              controller: _email,
              label: 'Email',
              hint: 'ime@domena.ba',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              onChanged: clearServerError,
              forceErrorText: serverError('email'),
              validator: Validators.combine([
                Validators.required('Email je obavezan.'),
                Validators.maxLength(256, 'Email može imati najviše 256 znakova.'),
                Validators.email,
              ]),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            OtpField(
              controller: _code,
              label: 'Kod iz emaila',
              large: true,
              textInputAction: TextInputAction.next,
              onChanged: clearServerError,
              forceErrorText: serverError('code'),
              validator: Validators.combine([Validators.required('Kod je obavezan.'), Validators.code]),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            TorvinTextField(
              controller: _newPassword,
              label: 'Nova lozinka',
              helper: '8–100 znakova, veliko i malo slovo, broj i specijalni znak',
              obscureText: _obscureNew,
              suffix: AuthEyeButton(obscured: _obscureNew, onPressed: () => setState(() => _obscureNew = !_obscureNew)),
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: clearServerError,
              forceErrorText: serverError('newPassword'),
              validator: Validators.combine([
                Validators.required('Nova lozinka je obavezna.'),
                Validators.strongPassword,
              ]),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            TorvinTextField(
              controller: _confirmPassword,
              label: 'Potvrda lozinke',
              obscureText: _obscureConfirm,
              suffix: AuthEyeButton(
                obscured: _obscureConfirm,
                onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
              ),
              textInputAction: TextInputAction.done,
              onChanged: clearServerError,
              onFieldSubmitted: (_) => _submit(),
              forceErrorText: serverError('confirmPassword'),
              validator: Validators.combine([
                Validators.required('Potvrda lozinke je obavezna.'),
                Validators.matches(() => _newPassword.text),
              ]),
            ),
            const SizedBox(height: AppConstants.spacingSM),
            FormErrorText(apiError?.message),
            const Spacer(),
            const SizedBox(height: AppConstants.spacingLG),
            SubmitButton(label: 'Promijeni lozinku', busy: busy, onPressed: _submit),
            const SizedBox(height: AppConstants.spacingRow),
            AuthLinkRow(label: 'Nazad na prijavu', onPressed: () => context.go(AppRoutes.login)),
          ],
        ),
      );
        },
      ),
    );
  }
}
