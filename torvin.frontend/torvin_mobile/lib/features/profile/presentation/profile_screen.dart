import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/bottom_inset.dart';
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
            IconButton(
              style: IconButton.styleFrom(
                fixedSize: const Size.square(AppConstants.subpageActionSize),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                overlayColor: Colors.transparent,
              ),
              tooltip: 'Odjava',
              onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
              icon: const Icon(LucideIcons.logOut),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = widget.profile;

    // Obična kolona umjesto `ListView`, da polja forme ne nestanu (i izgube unos) kad izađu iz vidnog polja
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingLG,
        AppConstants.detailsTopPadding,
        AppConstants.spacingLG,
        AppConstants.spacingLG,
      ).withBottomInset(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Photo(profile: profile),
          const SizedBox(height: AppConstants.spacingLG),
          Text('Korisničko ime: ${profile.username}', style: theme.textTheme.bodyMedium),
          Text('Email: ${profile.email}', style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppConstants.spacingSM),
          const InfoNote('Korisničko ime i email se ne mijenjaju.'),
          const SizedBox(height: AppConstants.spacingMD),
          _DataForm(profile: profile),
          const SizedBox(height: AppConstants.spacingLG),
          const SectionHeader(title: 'Sigurnost'),
          const SizedBox(height: AppConstants.spacingRow),
          if (_passwordOpen)
            _PasswordForm(onDone: () => setState(() => _passwordOpen = false))
          else
            OutlinedButton.icon(
              onPressed: () => setState(() => _passwordOpen = true),
              icon: const Icon(LucideIcons.keyRound),
              label: const Text('Izmijeni lozinku'),
            ),
          const SizedBox(height: AppConstants.spacingLG),
          Row(
            children: [
              Expanded(child: Text('Tema', style: theme.textTheme.titleSmall)),
              const ThemeModeButton(),
            ],
          ),
          const SizedBox(height: AppConstants.spacingRow),
          OutlinedButton.icon(
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(LucideIcons.logOut),
            label: const Text('Odjava'),
          ),
        ],
      ),
    );
  }
}

class _Photo extends ConsumerStatefulWidget {
  const _Photo({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_Photo> createState() => _PhotoState();
}

class _PhotoState extends ConsumerState<_Photo> {
  static const double _size = 96;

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
    final profile = widget.profile;
    return Column(
      children: [
        ProfileAvatar(firstName: profile.firstName, lastName: profile.lastName, size: _size, initialsSize: 28),
        const SizedBox(height: AppConstants.spacingSM),
        MenuAnchor(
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
          builder: (context, controller, _) => TextButton.icon(
            onPressed: _busy ? null : () => controller.isOpen ? controller.close() : controller.open(),
            icon: _busy ? const ButtonLoader() : const Icon(LucideIcons.camera),
            label: const Text('Promijeni sliku'),
          ),
        ),
        FormErrorText(_error),
      ],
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
  late final _firstName = TextEditingController(text: widget.profile.firstName);
  late final _lastName = TextEditingController(text: widget.profile.lastName);
  late final _phone = TextEditingController(text: widget.profile.phoneNumber ?? '');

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
    final phone = _phone.text.trim();
    final saved = await ref
        .read(profileRepositoryProvider)
        .update(
          firstName: _firstName.text.trim(),
          lastName: _lastName.text.trim(),
          phoneNumber: phone.isEmpty ? null : phone,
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
      showTorvinSnackBar(context, 'Podaci su sačuvani.');
    }
  });

  FormFieldValidator<String> _name(String label) => Validators.combine([
    Validators.required('$label je obavezno.'),
    Validators.trimmedMaxLength(50, '$label može imati najviše 50 znakova.'),
  ]);

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TorvinTextField(
            controller: _firstName,
            label: 'Ime',
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            onChanged: clearServerError,
            forceErrorText: serverError('firstName'),
            validator: _name('Ime'),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          TorvinTextField(
            controller: _lastName,
            label: 'Prezime',
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            onChanged: clearServerError,
            forceErrorText: serverError('lastName'),
            validator: _name('Prezime'),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          TorvinTextField(
            controller: _phone,
            label: 'Telefon',
            optional: true,
            hint: '+387 61 234 567',
            keyboardType: TextInputType.phone,
            onChanged: clearServerError,
            forceErrorText: serverError('phoneNumber'),
            validator: Validators.phone,
          ),
          const SizedBox(height: AppConstants.spacingSM),
          FormErrorText(apiError?.message),
          const SizedBox(height: AppConstants.spacingSM),
          SubmitButton(label: 'Sačuvaj', busy: busy, onPressed: _save),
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
