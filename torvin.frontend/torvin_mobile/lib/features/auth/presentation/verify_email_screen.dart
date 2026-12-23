import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import 'widgets/auth_hero.dart';
import 'widgets/auth_parts.dart';
import 'widgets/auth_scaffold.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.step});

  final EmailStep step;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> with ApiFormState<VerifyEmailScreen> {
  /// Pauza između dva koda, ista kao na serveru.
  static const int _resendSeconds = 60;

  late final _email = TextEditingController(text: widget.step.email);
  final _code = TextEditingController();
  final _emailField = GlobalKey<FormFieldState<String>>();
  late String? _notice = widget.step.notice;
  Timer? _countdown;
  int _secondsLeft = 0;
  bool _resending = false;

  @override
  void dispose() {
    _countdown?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() => submit(() async {
        await ref.read(authRepositoryProvider).verifyEmail(email: _email.text.trim(), code: _code.text.trim());
        if (mounted) {
          context.go(AppRoutes.login, extra: 'Račun je verifikovan. Prijavite se.');
        }
      });

  // Za novi kod treba samo ispravan email, pa se kod ne provjerava
  Future<void> _resend() async {
    if (!_emailField.currentState!.validate()) {
      return;
    }
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).resendVerification(email: _email.text.trim());
      if (mounted) {
        // Server odgovara isto za svaki email, pa ni poruka ne tvrdi da nalog postoji
        setState(() => _notice = 'Ako nalog čeka potvrdu, poslali smo novi kod.');
        _startCountdown();
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _notice = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _resending = false);
      }
    }
  }

  void _startCountdown() {
    _countdown?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) {
        timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final notice = _notice;

    return AuthScaffold(
      hero: AuthHero.icon(icon: LucideIcons300.mail, onBack: () => context.go(AppRoutes.login)),
      title: 'Potvrda emaila',
      subtitle: 'Unesite email s kojim ste se registrovali i kod koji smo vam poslali.',
      // Builder: tekstovi forme uzimaju auth temu, a ne temu aplikacije
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final secondary = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
          return Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppConstants.spacingLG),
            if (notice != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(notice, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
              ),
              const SizedBox(height: AppConstants.spacingMD),
            ],
            TorvinTextField(
              key: _emailField,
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
            const SizedBox(height: 20),
            OtpField(
              controller: _code,
              label: 'Kod za potvrdu',
              large: true,
              textInputAction: TextInputAction.done,
              onChanged: clearServerError,
              onFieldSubmitted: (_) => _submit(),
              forceErrorText: serverError('code'),
              validator: Validators.combine([Validators.required('Kod je obavezan.'), Validators.code]),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            if (_secondsLeft > 0)
              Text.rich(
                TextSpan(
                  text: 'Novi kod možete zatražiti za ',
                  children: [
                    TextSpan(
                      text: '${_secondsLeft ~/ 60}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
                      style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                    ),
                  ],
                ),
                style: secondary,
              )
            else
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Nemate kod ili je istekao?', style: secondary),
                  AuthTextLink(label: 'Pošalji novi kod', onPressed: _resending ? null : _resend),
                ],
              ),
            const SizedBox(height: AppConstants.spacingSM),
            FormErrorText(apiError?.message),
            const Spacer(),
            const SizedBox(height: AppConstants.spacingLG),
            SubmitButton(label: 'Potvrdi email', busy: busy, onPressed: _submit),
            const SizedBox(height: AppConstants.spacingRow),
            AuthLinkRow(
              question: 'Već ste potvrdili?',
              label: 'Nazad na prijavu',
              onPressed: () => context.go(AppRoutes.login),
            ),
          ],
        ),
      );
        },
      ),
    );
  }
}
