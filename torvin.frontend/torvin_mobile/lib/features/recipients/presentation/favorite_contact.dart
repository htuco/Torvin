import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/photo_avatar.dart';
import '../data/recipient_models.dart';

/// Šta je korisnik izabrao na kontakt kartici. Nadimak se mijenja na samoj kartici, pa nije među izborima.
enum ContactAction { send, request, remove }

/// Kontakt kartica omiljenog primaoca, u istom okviru kao ostali dijalozi. `onRename` sačuva nadimak (`null` ga briše), a
/// njegova greška stoji ispod polja. Vraća izabranu radnju, a `null` kad korisnik zatvori karticu.
Future<ContactAction?> showFavoriteContact(
  BuildContext context, {
  required FavoriteRecipientResponse favorite,
  required Future<void> Function(String? nickname) onRename,
}) => showTorvinDialog<ContactAction>(
  context,
  builder: (_) => _ContactCard(favorite: favorite, onRename: onRename),
);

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

    // Nazad i klik van kartice je ne zatvaraju dok se nadimak čuva
    return PopScope(
      canPop: !busy,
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppConstants.spacingRow,
                  children: [
                    PhotoAvatar(
                      photoKey: favorite.photoKey,
                      firstName: favorite.firstName,
                      lastName: favorite.lastName,
                      size: AppConstants.contactAvatarSize,
                      initialsSize: AppConstants.contactInitialsSize,
                    ),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: AppConstants.contactAvatarSize),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(favorite.fullName, style: theme.textTheme.titleLarge),
                            Text(
                              '@${favorite.username}',
                              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                    TorvinCloseButton(onPressed: busy ? null : () => Navigator.of(context).pop()),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingMD),
                // Dok se nadimak uređuje, ostaje samo njegovo dugme, da se ne pošalje novac umjesto čuvanja
                if (_editing) _form() else ..._view(scheme),
              ],
            ),
          ),
        ),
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
      _NicknameRow(nickname: _saved, onTap: () => setState(() => _editing = true)),
      const SizedBox(height: AppConstants.spacingMD),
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

/// Nadimak s olovkom, preko cijele širine. Bez nadimka nudi dodavanje.
class _NicknameRow extends StatelessWidget {
  const _NicknameRow({required this.nickname, required this.onTap});

  final String? nickname;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppConstants.radiusControl);
    return Semantics(
      button: true,
      label: nickname == null ? 'Dodaj nadimak' : 'Nadimak $nickname, izmijeni',
      // Bez ovoga čitač ekrana vidi dugme, a ne može ga pritisnuti
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppConstants.buttonHeight),
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingSM),
            child: Row(
              spacing: AppConstants.spacingSM,
              children: [
                if (nickname != null)
                  Text('Nadimak', style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                Expanded(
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
