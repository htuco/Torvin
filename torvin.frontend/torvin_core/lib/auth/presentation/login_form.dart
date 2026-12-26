import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../api/api_exception.dart';
import '../../forms/api_form_state.dart';
import '../../theme/app_constants.dart';
import '../../validation/validators.dart';
import '../../widgets/form_error_text.dart';
import '../../widgets/submit_button.dart';
import '../../widgets/torvin_text_field.dart';
import '../auth_providers.dart';
import '../client_app.dart';

/// Forma prijave za obje aplikacije. Poslije uspjeha router sam vodi na početnu, jer prati auth stanje.
class LoginForm extends ConsumerStatefulWidget {
  const LoginForm({
    super.key,
    required this.app,
    this.notice,
    this.links = const [],
    this.loginHint,
    this.passwordHint,
    this.passwordLabelAction,
    this.passwordIconSize,
    this.errorBuilder,
    this.pinActions = false,
    this.fieldGap = AppConstants.spacingMD,
    this.submitGap = AppConstants.spacingLG,
    this.topGap = AppConstants.spacingXS,
    this.submitIcon,
    this.clearPasswordOnError = false,
  });

  final String? loginHint;
  final String? passwordHint;

  /// Link desno od labele lozinke.
  final Widget? passwordLabelAction;

  /// Veličina ikone oka. Bez nje ostaje Materialova.
  final double? passwordIconSize;

  /// Okvir greške iznad polja. Bez njega greška stoji kao tekst iznad dugmeta.
  final Widget Function(ApiException error)? errorBuilder;

  /// Razmak ispod poruke i okvira greške, i između polja.
  final double fieldGap;

  /// Razmak iznad dugmeta.
  final double submitGap;

  /// Koliko forma s [errorBuilder] stoji niže dok greške nema.
  final double topGap;

  final IconData? submitIcon;

  /// Poslije pogrešnih podataka lozinka se briše, a korisničko ime ostaje.
  final bool clearPasswordOnError;

  /// Dugme i linkovi stoje na dnu dostupne visine. Traži ograničenu visinu roditelja.
  final bool pinActions;

  final ClientApp app;

  /// Poruka iznad forme, npr. "Račun je verifikovan. Prijavite se."
  final String? notice;

  /// Linkovi ispod dugmeta (registracija, zaboravljena lozinka...).
  final List<Widget> links;

  /// Server ne kaže koje polje je pogrešno. 400 s greškama po poljima je validacija, a ne pogrešni podaci.
  static bool isWrongCredentials(ApiException error) => error.statusCode == 400 && error.fieldErrors.isEmpty;

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<LoginForm> with ApiFormState<LoginForm> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _passwordField = GlobalKey<FormFieldState<String>>();
  final _passwordFocus = FocusNode();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // `apiError` može biti od prošlog slanja kad validacija zaustavi ovo, pa se ishod pamti ovdje
    var rejected = false;
    await submit(() async {
      try {
        await ref
            .read(authControllerProvider.notifier)
            .signIn(login: _login.text.trim(), password: _password.text, app: widget.app);
      } on ApiException catch (error) {
        rejected = LoginForm.isWrongCredentials(error);
        rethrow;
      }
    });
    if (mounted && widget.clearPasswordOnError && rejected) {
      _password.clear();
      // Obrisano polje se ne smije odmah požaliti da je prazno
      _passwordField.currentState?.reset();
      _passwordFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notice = widget.notice;
    final errorBuilder = widget.errorBuilder;
    final error = apiError;

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            Text(notice, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary)),
            SizedBox(height: widget.fieldGap),
          ],
          if (errorBuilder != null)
            // Bez greške forma stoji niže, a okvir greške zauzima i taj razmak
            if (error == null)
              SizedBox(height: widget.topGap)
            else ...[
              errorBuilder(error),
              SizedBox(height: widget.fieldGap),
            ],
          TorvinTextField(
            controller: _login,
            label: 'Korisničko ime ili email',
            hint: widget.loginHint,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            onChanged: clearServerError,
            forceErrorText: serverError('login'),
            validator: Validators.combine([
              Validators.required('Korisničko ime ili email je obavezno.'),
              Validators.maxLength(256, 'Korisničko ime ili email može imati najviše 256 znakova.'),
            ]),
          ),
          SizedBox(height: widget.fieldGap),
          TorvinTextField(
            key: _passwordField,
            controller: _password,
            focusNode: _passwordFocus,
            label: 'Lozinka',
            hint: widget.passwordHint,
            labelAction: widget.passwordLabelAction,
            // Korisnik poslije pogrešnih podataka prvo ponavlja lozinku
            highlightError: errorBuilder != null && error != null && LoginForm.isWrongCredentials(error),
            suffix: IconButton(
              tooltip: _obscurePassword ? 'Prikaži lozinku' : 'Sakrij lozinku',
              icon: Icon(_obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff, size: widget.passwordIconSize),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onChanged: clearServerError,
            onFieldSubmitted: (_) => _submit(),
            forceErrorText: serverError('password'),
            validator: Validators.combine([
              Validators.required('Lozinka je obavezna.'),
              Validators.maxLength(100, 'Lozinka može imati najviše 100 znakova.'),
            ]),
          ),
          if (errorBuilder == null) ...[
            const SizedBox(height: AppConstants.spacingSM),
            FormErrorText(error?.message),
          ],
          if (widget.pinActions) const Spacer(),
          SizedBox(height: widget.submitGap),
          SubmitButton(label: 'Prijavi se', icon: widget.submitIcon, busy: busy, onPressed: _submit),
          if (widget.links.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacingRow),
            ...widget.links,
          ],
        ],
      ),
    );
  }
}
