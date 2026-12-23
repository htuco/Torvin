import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import 'registration_verify_step.dart';
import 'widgets/auth_hero.dart';
import 'widgets/auth_parts.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/password_strength.dart';
import 'widgets/step_progress.dart';

/// Registracija u četiri koraka. Sva polja žive ovdje, pa uneseni podaci ostaju pri povratku. U formi su samo polja
/// trenutnog koraka, pa "Nastavi" provjerava samo njih.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

/// Rečenica na hero-u, naslov, podnaslov i polja servera jednog koraka.
const _steps = [
  (
    sentence: 'Dva minute i kartica je vaša.',
    title: 'Vaši podaci',
    subtitle: 'Kako da vam se obraćamo?',
    fields: ['firstName', 'lastName', 'phoneNumber'],
  ),
  (
    sentence: 'Još malo, obećavamo.',
    title: 'Vaš račun',
    subtitle: 'Na ovaj email šaljemo kod za potvrdu.',
    fields: ['username', 'email'],
  ),
  (
    sentence: 'Zaključajte dobro. Ovo je novac.',
    title: 'Lozinka',
    subtitle: 'Birajte nešto što samo vi znate.',
    fields: ['password', 'confirmPassword'],
  ),
];

class _RegisterScreenState extends ConsumerState<RegisterScreen> with ApiFormState<RegisterScreen> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _scroll = ScrollController();
  bool _obscurePassword = true;
  int _step = 1;

  /// Email naloga koji je napravljen; od tada se prikazuje korak potvrde.
  String? _registeredEmail;

  @override
  void dispose() {
    for (final controller in [_firstName, _lastName, _phone, _username, _email, _password, _confirmPassword]) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  /// Uneseni broj uz pozivni +387, bez vodeće nule. Broj koji već počinje s + ostaje kakav je.
  static String? _fullPhone(String input) {
    final phone = input.trim();
    if (phone.isEmpty) {
      return null;
    }
    return phone.startsWith('+') ? phone : '+387 ${phone.replaceFirst(RegExp('^0+'), '')}';
  }

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  void _back() {
    if (busy) {
      return;
    }
    if (_step == 1) {
      context.go(AppRoutes.login);
    } else {
      _goTo(_step - 1);
    }
  }

  void _next() {
    final invalid = formKey.currentState!.validateGranularly();
    if (invalid.isEmpty) {
      _goTo(_step + 1);
    } else {
      // Na niskom ekranu ili uz tastaturu prva greška može biti van vidnog dijela
      // Na sredinu, jer ekran nema `AppBar` pa bi vrh bio pod statusnom trakom
      Scrollable.ensureVisible(invalid.first.context, alignment: 0.5, duration: const Duration(milliseconds: 200));
    }
  }

  Future<void> _register() async {
    await submit(() async {
      final email = _email.text.trim();
      await ref.read(authRepositoryProvider).register(
            firstName: _firstName.text.trim(),
            lastName: _lastName.text.trim(),
            username: _username.text.trim(),
            email: email,
            phoneNumber: _fullPhone(_phone.text),
            password: _password.text,
            confirmPassword: _confirmPassword.text,
          );
      if (mounted) {
        setState(() => _registeredEmail = email);
      }
    });

    // Greška servera po polju (zauzeto ime ili email) vraća na korak tog polja
    final errors = apiError?.fieldErrors.keys;
    if (mounted && errors != null) {
      final index = _steps.indexWhere((step) => step.fields.any(errors.contains));
      if (index >= 0 && index + 1 != _step) {
        _goTo(index + 1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final registeredEmail = _registeredEmail;
    if (registeredEmail != null) {
      return RegistrationVerifyStep(email: registeredEmail);
    }

    final step = _steps[_step - 1];
    return PopScope(
      canPop: _step == 1 && !busy,
      // Sistemsko "nazad" radi isto što i dugme "Nazad"
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: AuthScaffold(
        hero: AuthHero.step(sentence: step.sentence, onBack: _back),
        header: StepProgress(_step),
        title: step.title,
        subtitle: step.subtitle,
        scrollController: _scroll,
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              // Ključ po koraku: polje ne smije naslijediti stanje polja s prethodnog koraka
              KeyedSubtree(
                key: ValueKey(_step),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppConstants.spacingMD,
                  children: switch (_step) {
                    1 => _personalFields(),
                    2 => _accountFields(),
                    _ => _passwordFields(),
                  },
                ),
              ),
              const SizedBox(height: AppConstants.spacingSM),
              FormErrorText(apiError?.message),
              const Spacer(),
              const SizedBox(height: AppConstants.spacingLG),
              _actions(),
              const SizedBox(height: AppConstants.spacingRow),
              AuthLinkRow(
                question: 'Već imate račun?',
                label: 'Prijavite se',
                onPressed: () => context.go(AppRoutes.login),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actions() {
    final forward = _step < _steps.length
        ? SubmitButton(label: 'Nastavi', icon: LucideIcons.arrowRight, busy: false, onPressed: _next)
        : SubmitButton(label: 'Registruj se', icon: LucideIcons.arrowRight, busy: busy, onPressed: _register);

    if (_step == 1) {
      return forward;
    }
    return Row(
      spacing: AppConstants.spacingRow,
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : _back,
            icon: const Icon(LucideIcons.chevronLeft),
            label: const Text('Nazad'),
          ),
        ),
        Expanded(child: forward),
      ],
    );
  }

  List<Widget> _personalFields() => [
        TorvinTextField(
          controller: _firstName,
          label: 'Ime',
          hint: 'Amra',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.givenName],
          onChanged: clearServerError,
          forceErrorText: serverError('firstName'),
          validator: Validators.combine([
            Validators.required('Ime je obavezno.'),
            Validators.maxLength(50, 'Ime može imati najviše 50 znakova.'),
          ]),
        ),
        TorvinTextField(
          controller: _lastName,
          label: 'Prezime',
          hint: 'Hodžić',
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.familyName],
          onChanged: clearServerError,
          forceErrorText: serverError('lastName'),
          validator: Validators.combine([
            Validators.required('Prezime je obavezno.'),
            Validators.maxLength(50, 'Prezime može imati najviše 50 znakova.'),
          ]),
        ),
        TorvinTextField(
          controller: _phone,
          label: 'Telefon',
          labelNote: '(nije obavezan)',
          hint: '61 234 567',
          helper: 'Za brže slanje novca prijateljima iz imenika.',
          prefix: const _DialCode(),
          prefixPadding: const EdgeInsets.only(left: AppConstants.spacingSM, right: 10),
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          onChanged: clearServerError,
          onFieldSubmitted: (_) => _next(),
          forceErrorText: serverError('phoneNumber'),
          validator: (value) => Validators.phone(_fullPhone(value ?? '')),
        ),
      ];

  List<Widget> _accountFields() => [
        TorvinTextField(
          controller: _username,
          label: 'Korisničko ime',
          hint: 'amra_h',
          helper: '3–50 znakova: slova, cifre, tačka i donja crta',
          prefix: const _AtSign(),
          prefixPadding: const EdgeInsets.only(left: AppConstants.spacingMD),
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newUsername],
          onChanged: clearServerError,
          forceErrorText: serverError('username'),
          validator: Validators.combine([
            Validators.required('Korisničko ime je obavezno.'),
            Validators.username,
          ]),
        ),
        TorvinTextField(
          controller: _email,
          label: 'Email',
          hint: 'ime@domena.ba',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onChanged: clearServerError,
          onFieldSubmitted: (_) => _next(),
          forceErrorText: serverError('email'),
          validator: Validators.combine([
            Validators.required('Email je obavezan.'),
            Validators.maxLength(256, 'Email može imati najviše 256 znakova.'),
            Validators.email,
          ]),
        ),
      ];

  List<Widget> _passwordFields() => [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinTextField(
              controller: _password,
              label: 'Lozinka',
              hint: 'Unesite lozinku',
              obscureText: _obscurePassword,
              suffix: AuthEyeButton(
                obscured: _obscurePassword,
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: clearServerError,
              forceErrorText: serverError('password'),
              validator: Validators.combine([
                Validators.required('Lozinka je obavezna.'),
                Validators.strongPassword,
              ]),
            ),
            const SizedBox(height: AppConstants.spacingSM),
            PasswordStrength(password: _password),
            const FieldNote(helper: '8–100 znakova, veliko i malo slovo, broj i specijalni znak'),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TorvinTextField(
              controller: _confirmPassword,
              label: 'Potvrda lozinke',
              hint: 'Ponovite lozinku',
              obscureText: true,
              textInputAction: TextInputAction.done,
              onChanged: clearServerError,
              onFieldSubmitted: (_) => _register(),
              forceErrorText: serverError('confirmPassword'),
              validator: Validators.combine([
                Validators.required('Potvrda lozinke je obavezna.'),
                Validators.matches(() => _password.text),
              ]),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([_password, _confirmPassword]),
              builder: (context, _) =>
                  _confirmPassword.text.isNotEmpty && _confirmPassword.text == _password.text
                      ? const AuthSuccessNote('Lozinke se poklapaju')
                      : const SizedBox.shrink(),
            ),
          ],
        ),
      ];
}

/// "@" ispred korisničkog imena: sekundaran, veličine teksta polja.
class _AtSign extends StatelessWidget {
  const _AtSign();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text('@', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant));
  }
}

/// Pozivni broj lijevo u polju telefona.
class _DialCode extends StatelessWidget {
  const _DialCode();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      // `widthFactor`: čip je širok koliko i tekst, a ne koliko polje dopušta
      child: Center(
        widthFactor: 1,
        child: Text('+387', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
      ),
    );
  }
}
