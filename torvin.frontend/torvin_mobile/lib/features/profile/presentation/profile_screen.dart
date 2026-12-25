import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/dial_code.dart';
import '../../../app/widgets/header_action_button.dart';
import '../../../app/widgets/profile_avatar.dart';
import '../../auth/presentation/widgets/auth_parts.dart';
import '../../dashboard/data/dashboard_providers.dart';
import '../data/profile_providers.dart';

/// Profil (upute §2): lični podaci i slika, promjena lozinke uz staru, tema i odjava. Ulaz je avatar na Početnoj.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          // Odjava mora biti dostupna i kad se profil ne učita
          if (profile.hasError && !profile.hasValue)
            HeaderActionButton(
              tooltip: 'Odjava',
              icon: LucideIcons.logOut,
              onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            ),
        ],
      ),
      body: profile.when(
        loading: () => const SkeletonList(padding: EdgeInsets.all(AppConstants.spacingLG)),
        error: (error, _) => ErrorState.screen(
          title: 'Profil se nije učitao',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(profileProvider),
        ),
        data: (data) => _ProfileBody(profile: data),
      ),
    );
  }
}

class _ProfileBody extends ConsumerStatefulWidget {
  const _ProfileBody({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<_ProfileBody> {
  bool _passwordOpen = false;

  Future<void> _signOut() async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.logOut,
      title: 'Odjaviti se?',
      message: 'Za ponovni ulaz će trebati korisničko ime i lozinka.',
      confirmLabel: 'Odjavi se',
    );
    if (confirmed && mounted) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = widget.profile;
    final version = ref.watch(appVersionProvider).value;

    // Obična kolona umjesto `ListView`, da polja forme ne nestanu (i izgube unos) kad izađu iz vidnog polja
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingLG,
        AppConstants.cardDetailsTop,
        AppConstants.spacingLG,
        AppConstants.spacingLG,
      ).withBottomInset(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppConstants.filterSheetGap,
        children: [
          _Identity(profile: profile),
          _LockedData(profile: profile),
          Text('Lični podaci', style: theme.textTheme.titleLarge),
          _DataForm(profile: profile),
          Text('Sigurnost i izgled', style: theme.textTheme.titleLarge),
          DetailsPanel(
            children: [
              InkWell(
                onTap: () => setState(() => _passwordOpen = !_passwordOpen),
                child: _ActionRow(
                  icon: LucideIcons.keyRound,
                  title: 'Lozinka',
                  subtitle: 'Izmijeni lozinku',
                  trailing: Icon(LucideIcons.chevronRight, size: AppConstants.iconSize, color: scheme.onSurfaceVariant),
                ),
              ),
              const _ActionRow(icon: LucideIcons.moon, title: 'Tema', trailing: _ThemeSwitch()),
            ],
          ),
          if (_passwordOpen) _PasswordForm(onDone: () => setState(() => _passwordOpen = false)),
          OutlinedButton.icon(
            onPressed: _signOut,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppConstants.signOutHeight),
              backgroundColor: scheme.surfaceContainerLowest,
              foregroundColor: scheme.onPrimaryContainer,
              side: BorderSide(color: context.torvinColors.errorBorder),
            ),
            icon: const Icon(LucideIcons.logOut),
            label: const Text('Odjavi se'),
          ),
          if (version != null)
            Text(
              'Torvin · verzija $version',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(color: context.torvinColors.subdued),
            ),
        ],
      ),
    );
  }
}

/// Kartica identiteta (v3 §8): avatar 96 s dugmetom kamere, ime, korisničko ime i potvrda emaila.
class _Identity extends ConsumerStatefulWidget {
  const _Identity({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_Identity> createState() => _IdentityState();
}

class _IdentityState extends ConsumerState<_Identity> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.fieldError('image') ?? error.message);
      }
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Slika nije dostupna. Provjerite da aplikacija smije koristiti kameru i slike.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // Sve iz `ref` se uzima prije `await`, jer korisnik može otići s ekrana dok zahtjev traje
  Future<void> _pick(ImageSource source) => _run(() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final repository = ref.read(profileRepositoryProvider);
    final bytes = await ref.read(profilePhotoPickerProvider).pick(source);
    if (bytes == null) {
      return;
    }
    final upload = photoUpload(bytes);
    if (upload == null) {
      if (mounted) {
        setState(() => _error = 'Slika mora biti JPEG, PNG ili WebP.');
      }
      return;
    }
    await repository.setPhoto(upload);
    container.invalidate(profileProvider);
  });

  Future<void> _remove() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Ukloniti sliku?',
      message: 'Umjesto slike će se prikazivati vaši inicijali.',
      confirmLabel: 'Ukloni',
      destructive: true,
    );
    if (confirmed && mounted) {
      await _run(() async {
        final container = ProviderScope.containerOf(context, listen: false);
        await ref.read(profileRepositoryProvider).deletePhoto();
        container.invalidate(profileProvider);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = widget.profile;
    final camera = MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.camera, size: AppConstants.iconSize),
          onPressed: () => _pick(ImageSource.camera),
          child: const Text('Slikaj'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.image, size: AppConstants.iconSize),
          onPressed: () => _pick(ImageSource.gallery),
          child: const Text('Izaberi iz galerije'),
        ),
        if (profile.photoUrl != null)
          MenuItemButton(
            leadingIcon: const Icon(LucideIcons.trash2, size: AppConstants.iconSize),
            onPressed: _remove,
            child: const Text('Ukloni sliku'),
          ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'Promijeni sliku',
        onPressed: _busy ? null : () => controller.isOpen ? controller.close() : controller.open(),
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppConstants.closeButtonSize),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: scheme.primary,
          disabledBackgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledForegroundColor: scheme.onPrimary,
          side: BorderSide(color: scheme.surfaceContainerLowest, width: AppConstants.cameraBorder),
        ),
        icon: _busy ? const ButtonLoader() : const Icon(LucideIcons.camera),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingLG),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSheet),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        spacing: AppConstants.spacingRow,
        children: [
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(AppConstants.avatarRing),
                decoration: BoxDecoration(color: scheme.surfaceContainer, shape: BoxShape.circle),
                child: ProfileAvatar(
                  firstName: profile.firstName,
                  lastName: profile.lastName,
                  size: AppConstants.profileAvatarSize,
                  initialsSize: AppConstants.profileInitialsSize,
                ),
              ),
              Positioned(right: 0, bottom: 0, child: camera),
            ],
          ),
          Column(
            children: [
              Text(
                '${profile.firstName} ${profile.lastName}',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              Text('@${profile.username}', style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
          // Prijava bez potvrđenog emaila nije moguća, pa je kod prijavljenog korisnika uvijek potvrđen
          const StatusChip(label: 'Email potvrđen', tone: StatusTone.success, icon: LucideIcons.check),
          if (_error != null) FormErrorText(_error),
        ],
      ),
    );
  }
}

/// Korisničko ime i email: samo za čitanje, s katancem (v3 §8).
class _LockedData extends StatelessWidget {
  const _LockedData({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final lock = Icon(LucideIcons.lock, size: AppConstants.iconSize, color: context.torvinColors.subdued);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppConstants.spacingSM,
      children: [
        DetailsPanel(
          children: [
            _SettingRow(icon: LucideIcons.atSign, label: 'Korisničko ime', value: profile.username, trailing: lock),
            _SettingRow(icon: LucideIcons.mail, label: 'Email', value: profile.email, trailing: lock),
          ],
        ),
        Row(
          spacing: AppConstants.chipGap,
          children: [
            Icon(LucideIcons.lock, size: AppConstants.fieldNoteIconSize, color: context.torvinColors.subdued),
            Expanded(
              child: Text(
                'Korisničko ime i email se ne mogu mijenjati.',
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Red postavki: ikon-pločica, mala labela iznad vrijednosti i element desno.
class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.label, required this.value, required this.trailing});

  final IconData icon;
  final String label;
  final String value;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingSM),
      child: Row(
        spacing: AppConstants.spacingRow,
        children: [
          Container(
            width: AppConstants.listIconBox,
            height: AppConstants.listIconBox,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
            ),
            child: Icon(icon, size: AppConstants.iconSize, color: context.torvinColors.neutralChip),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                Text(value, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

/// Red s radnjom (lozinka, tema): crvena ikon-pločica, naslov 15/600 i opcioni podnaslov.
class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.title, required this.trailing, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subtitle = this.subtitle;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.servicePadding),
      child: Row(
        spacing: AppConstants.spacingRow,
        children: [
          Container(
            width: AppConstants.listIconBox,
            height: AppConstants.listIconBox,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppConstants.radiusControl),
            ),
            child: Icon(icon, size: AppConstants.iconSize, color: scheme.primary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitle != null)
                  Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

/// Tema: dva segmenta sa suncem i mjesecom, aktivni je svijetliji sa sjenom.
class _ThemeSwitch extends ConsumerWidget {
  const _ThemeSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;

    Widget segment(Brightness value, IconData icon, String tooltip) {
      final selected = brightness == value;
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            onTap: selected ? null : () => ref.read(themeModeControllerProvider.notifier).toggle(brightness),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: AppConstants.themeSegmentWidth,
              height: AppConstants.themeSegmentHeight,
              decoration: BoxDecoration(
                color: selected ? scheme.surfaceContainerLowest : null,
                borderRadius: BorderRadius.circular(AppConstants.segmentRadius),
                boxShadow: selected ? const [AppConstants.segmentShadow] : null,
              ),
              child: Icon(icon, size: AppConstants.iconSize, color: selected ? scheme.onSurface : scheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppConstants.segmentInset),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppConstants.segmentGap,
        children: [
          segment(Brightness.light, LucideIcons.sun, 'Svijetla tema'),
          segment(Brightness.dark, LucideIcons.moon, 'Tamna tema'),
        ],
      ),
    );
  }
}

class _DataForm extends ConsumerStatefulWidget {
  const _DataForm({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_DataForm> createState() => _DataFormState();
}

class _DataFormState extends ConsumerState<_DataForm> with ApiFormState {
  static const _prefix = '${Validators.dialCode} ';

  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();

  /// Zadnje sačuvane vrijednosti, na koje vraća "Poništi".
  late Profile _saved = widget.profile;

  /// Broj s domaćim pozivnim se uređuje bez njega (pozivni je u čipu), a strani broj ostaje cijeli u polju.
  bool get _local => _saved.phoneNumber?.startsWith(_prefix) ?? true;

  String get _savedPhone {
    final phone = _saved.phoneNumber ?? '';
    return phone.startsWith(_prefix) ? phone.substring(_prefix.length) : phone;
  }

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    _firstName.text = _saved.firstName;
    _lastName.text = _saved.lastName;
    _phone.text = _savedPhone;
  }

  /// "Poništi" i "Sačuvaj" se vide tek kad se nešto promijeni (v3 §8).
  bool get _changed =>
      _firstName.text != _saved.firstName || _lastName.text != _saved.lastName || _phone.text != _savedPhone;

  void _edited([String value = '']) {
    clearServerError(value);
    setState(() {});
  }

  void _reset() {
    FocusScope.of(context).unfocus();
    _fill();
    _edited();
    formKey.currentState!.validate();
  }

  String? _fullPhone() => _local ? Validators.fullPhone(_phone.text) : (_phone.text.trim().isEmpty ? null : _phone.text.trim());

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() => submit(() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final auth = ref.read(authControllerProvider.notifier);
    final saved = await ref
        .read(profileRepositoryProvider)
        .update(
          firstName: _firstName.text.trim(),
          lastName: _lastName.text.trim(),
          phoneNumber: _fullPhone(),
        );
    // Ime u sesiji (zaglavlje Početne) prati profil
    final session = container.read(authControllerProvider).value;
    if (session != null) {
      await auth.replaceSession(
        AuthSession(
          token: session.token,
          expiresAt: session.expiresAt,
          role: session.role,
          firstName: saved.firstName,
          lastName: saved.lastName,
        ),
      );
    }
    container.invalidate(profileProvider);
    container.invalidate(dashboardProvider);
    if (mounted) {
      // Forma pokazuje ono što je server sačuvao, pa "Poništi" i "Sačuvaj" nestaju
      setState(() {
        _saved = saved;
        _fill();
      });
      showTorvinSnackBar(context, 'Profil je sačuvan.');
    }
  });

  FormFieldValidator<String> _name(String label) => Validators.combine([
    Validators.required('$label je obavezno.'),
    Validators.trimmedMaxLength(50, '$label može imati najviše 50 znakova.'),
  ]);

  @override
  Widget build(BuildContext context) {
    Widget name(TextEditingController controller, String label, String field) => Expanded(
      child: TorvinTextField(
        controller: controller,
        label: label,
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.words,
        onChanged: _edited,
        forceErrorText: serverError(field),
        validator: _name(label),
      ),
    );

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppConstants.spacingMD,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppConstants.spacingRow,
            children: [name(_firstName, 'Ime', 'firstName'), name(_lastName, 'Prezime', 'lastName')],
          ),
          TorvinTextField(
            controller: _phone,
            label: 'Telefon',
            labelNote: '(nije obavezan)',
            hint: '61 234 567',
            prefix: _local ? const DialCode() : null,
            prefixPadding: const EdgeInsets.only(left: AppConstants.spacingSM, right: AppConstants.dialCodeGap),
            keyboardType: TextInputType.phone,
            onChanged: _edited,
            forceErrorText: serverError('phoneNumber'),
            validator: (value) => Validators.phone(_fullPhone()),
          ),
          if (apiError != null) FormErrorText(apiError?.message),
          if (_changed || busy)
            Row(
              spacing: AppConstants.spacingRow,
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: busy ? null : _reset, child: const Text('Poništi')),
                ),
                Expanded(child: SubmitButton(label: 'Sačuvaj', busy: busy, onPressed: _save)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Otvara se na zahtjev (upute §4): stara lozinka, nova i potvrda.
class _PasswordForm extends ConsumerStatefulWidget {
  const _PasswordForm({required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends ConsumerState<_PasswordForm> with ApiFormState {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _change() => submit(() async {
    // Server je poslije ovog zahtjeva poništio stari token, pa se novi snima i kad korisnik ode s ekrana
    final auth = ref.read(authControllerProvider.notifier);
    final session = await ref
        .read(profileRepositoryProvider)
        .changePassword(currentPassword: _current.text, newPassword: _next.text, confirmPassword: _confirm.text);
    await auth.replaceSession(session);
    if (mounted) {
      showTorvinSnackBar(context, 'Lozinka je promijenjena.');
      widget.onDone();
    }
  });

  Widget _field(
    TextEditingController controller,
    String label,
    String name,
    FormFieldValidator<String> validator, {
    String? helper,
  }) => TorvinTextField(
    controller: controller,
    label: label,
    helper: helper,
    obscureText: _obscure,
    suffix: AuthEyeButton(obscured: _obscure, onPressed: () => setState(() => _obscure = !_obscure)),
    onChanged: clearServerError,
    forceErrorText: serverError(name),
    validator: validator,
  );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(_current, 'Trenutna lozinka', 'currentPassword', Validators.required('Trenutna lozinka je obavezna.')),
          const SizedBox(height: AppConstants.spacingMD),
          _field(
            _next,
            'Nova lozinka',
            'newPassword',
            Validators.combine([Validators.required('Nova lozinka je obavezna.'), Validators.strongPassword]),
            helper: '8–100 znakova, veliko i malo slovo, broj i specijalni znak',
          ),
          const SizedBox(height: AppConstants.spacingMD),
          _field(
            _confirm,
            'Potvrda lozinke',
            'confirmPassword',
            Validators.combine([
              Validators.required('Potvrda lozinke je obavezna.'),
              Validators.matches(() => _next.text),
            ]),
          ),
          const SizedBox(height: AppConstants.spacingSM),
          FormErrorText(apiError?.message),
          const SizedBox(height: AppConstants.spacingSM),
          SubmitButton(label: 'Promijeni lozinku', busy: busy, onPressed: _change),
          const SizedBox(height: AppConstants.spacingSM),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: busy ? null : widget.onDone,
            child: const Text('Odustani'),
          ),
        ],
      ),
    );
  }
}
