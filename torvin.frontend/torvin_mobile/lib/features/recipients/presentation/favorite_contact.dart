import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/photo_avatar.dart';
import '../data/recipient_models.dart';

/// Šta je korisnik izabrao na kontakt kartici. Nadimak se mijenja na samoj kartici, pa nije među izborima.
enum ContactAction { send, request, remove }

/// Slika ili inicijali u redu liste i na kontakt kartici: isti tag, pa slika iz reda preleti na karticu.
class FavoriteAvatar extends StatelessWidget {
  const FavoriteAvatar({super.key, required this.favorite, this.size = AppConstants.listIconBox, this.initialsSize});

  final FavoriteRecipientResponse favorite;
  final double size;
  final double? initialsSize;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'favorite-avatar-${favorite.id}',
    child: PhotoAvatar(
      photoUrl: favorite.photoUrl,
      firstName: favorite.firstName,
      lastName: favorite.lastName,
      size: size,
      initialsSize: initialsSize,
    ),
  );
}

/// Kontakt kartica omiljenog primaoca u sredini ekrana, nad istim zatamnjenjem kao dijalog. `onRename` sačuva nadimak (`null`
/// ga briše), a njegova greška stoji ispod polja. Vraća izabranu radnju, a `null` kad korisnik zatvori karticu.
Future<ContactAction?> showFavoriteContact(
  BuildContext context, {
  required FavoriteRecipientResponse favorite,
  required Future<void> Function(String? nickname) onRename,
}) {
  final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppConstants.contactOpenDuration;
  // `PageRoute`, a ne dijalog, jer `Hero` leti samo između stranica
  return Navigator.of(context, rootNavigator: true).push<ContactAction>(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Zatvori',
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, animation, _) => DialogBackdrop(
        child: Center(
          child: SingleChildScrollView(
            // Tastatura podiže karticu, da polje nadimka ostane vidljivo
            padding: const EdgeInsets.all(AppConstants.spacingLG) + MediaQuery.viewInsetsOf(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppConstants.dialogMaxWidth),
              child: ScaleTransition(
                scale: animation.drive(Tween(begin: 0.94, end: 1.0).chain(CurveTween(curve: Curves.easeOutCubic))),
                child: _ContactCard(favorite: favorite, onRename: onRename),
              ),
            ),
          ),
        ),
      ),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _ContactCard extends StatefulWidget {
  const _ContactCard({required this.favorite, required this.onRename});

  final FavoriteRecipientResponse favorite;
  final Future<void> Function(String? nickname) onRename;

  @override
  State<_ContactCard> createState() => _ContactCardState();
}

class _ContactCardState extends State<_ContactCard> with ApiFormState {
  late String? _saved = widget.favorite.nickname;
  late final _nickname = TextEditingController(text: _saved ?? '');
  bool _editing = false;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  void _save() {
    final text = _nickname.text.trim();
    final nickname = text.isEmpty ? null : text;
    if (nickname == _saved) {
      setState(() => _editing = false);
      return;
    }
    submit(() async {
      await widget.onRename(nickname);
      if (mounted) {
        setState(() {
          _saved = nickname;
          _editing = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final favorite = widget.favorite;
    const overhang = AppConstants.contactAvatarSize / 2;

    // Nazad i klik van kartice je ne zatvaraju dok se nadimak čuva
    return PopScope(
      canPop: !busy,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: overhang),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppConstants.radiusSheet),
                boxShadow: const [AppConstants.dialogShadow],
              ),
              child: Material(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppConstants.radiusSheet),
                child: Padding(
                  padding: const EdgeInsets.all(AppConstants.spacingLG),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: TorvinCloseButton(onPressed: busy ? null : () => Navigator.of(context).pop()),
                      ),
                      const SizedBox(height: AppConstants.spacingSM),
                      Text(favorite.fullName, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                      Text(
                        '@${favorite.username}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppConstants.spacingRow),
                      // Dok se nadimak uređuje, ostaje samo njegovo dugme, da se ne pošalje novac umjesto čuvanja
                      if (_editing) _form() else ..._view(scheme),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Obrub u boji kartice odvaja sliku od zatamnjene pozadine
          Container(
            padding: const EdgeInsets.all(AppConstants.contactAvatarRing),
            decoration: BoxDecoration(color: scheme.surfaceContainerLowest, shape: BoxShape.circle),
            child: FavoriteAvatar(
              favorite: favorite,
              size: AppConstants.contactAvatarSize - 2 * AppConstants.contactAvatarRing,
              initialsSize: AppConstants.contactInitialsSize,
            ),
          ),
        ],
      ),
    );
  }

  /// Uži razmak sa strane, da oba dugmeta stanu u jedan red i na 360.
  static final ButtonStyle _actionStyle = ButtonStyle(
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppConstants.spacingRow)),
  );

  List<Widget> _view(ColorScheme scheme) {
    void choose(ContactAction action) => Navigator.of(context).pop(action);
    return [
      Center(
        child: _NicknamePill(nickname: _saved, onTap: () => setState(() => _editing = true)),
      ),
      const SizedBox(height: AppConstants.spacingLG),
      Row(
        spacing: AppConstants.spacingRow,
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => choose(ContactAction.send),
              style: _actionStyle,
              icon: const Icon(LucideIcons.send, size: AppConstants.iconSize),
              label: const Text('Pošalji novac'),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => choose(ContactAction.request),
            style: _actionStyle,
            icon: const Icon(LucideIcons.handCoins, size: AppConstants.iconSize),
            label: const Text('Zatraži'),
          ),
        ],
      ),
      const SizedBox(height: AppConstants.spacingSM),
      TextButton(
        onPressed: () => choose(ContactAction.remove),
        style: TextButton.styleFrom(
          foregroundColor: scheme.error,
          minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('Ukloni iz omiljenih'),
      ),
    ];
  }

  Widget _form() => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TorvinTextField(
          controller: _nickname,
          label: 'Nadimak',
          optional: true,
          hint: 'npr. Cimerka',
          helper: 'Vidite ga samo vi. Prazno polje briše nadimak.',
          textCapitalization: TextCapitalization.sentences,
          validator: Validators.nickname,
          forceErrorText: serverError('nickname'),
          onChanged: clearServerError,
        ),
        FormErrorText(apiError?.message),
        const SizedBox(height: AppConstants.spacingRow),
        SubmitButton(label: 'Sačuvaj nadimak', busy: busy, onPressed: _save),
      ],
    ),
  );
}

/// Nadimak kao oznaka s olovkom. Bez nadimka nudi dodavanje.
class _NicknamePill extends StatelessWidget {
  const _NicknamePill({required this.nickname, required this.onTap});

  final String? nickname;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppConstants.radiusFull);
    return Semantics(
      button: true,
      label: nickname == null ? 'Dodaj nadimak' : 'Nadimak $nickname, izmijeni',
      excludeSemantics: true,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingRow, vertical: AppConstants.spacingSM),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppConstants.spacingSM,
              children: [
                Flexible(
                  child: Text(
                    nickname ?? 'Dodaj nadimak',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Icon(LucideIcons.pencil, size: AppConstants.filterTrailingIconSize, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
