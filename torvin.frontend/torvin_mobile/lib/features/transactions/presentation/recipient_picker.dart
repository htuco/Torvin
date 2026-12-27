import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/photo_avatar.dart';
import '../../../app/widgets/search_field.dart';
import '../../recipients/data/recipient_models.dart';
import '../../recipients/data/recipient_providers.dart';

/// Izbor primaoca u formi nove transakcije: omiljeni jednim dodirom, pretraga po imenu ili korisničkom imenu, ili
/// QR kod. Izbor drži roditelj, a ovaj widget samo prikazuje pretragu ili izabranog primaoca.
class RecipientPicker extends ConsumerStatefulWidget {
  const RecipientPicker({
    super.key,
    required this.selected,
    required this.favorites,
    required this.favoritesError,
    required this.onSelected,
    required this.onScan,
    required this.scanning,
    required this.error,
    required this.onEdited,
  });

  /// Pretraga kreće tek od ovoliko znakova, isto kao `RecipientService.MinQueryLength`.
  static const int minQueryLength = 3;

  final Recipient? selected;
  final List<FavoriteRecipientResponse> favorites;

  /// Omiljeni se nisu učitali. Pretraga i QR i dalje rade.
  final String? favoritesError;
  final ValueChanged<Recipient?> onSelected;
  final VoidCallback onScan;

  /// Dok server razrješava skeniran kod, dugme za QR čeka.
  final bool scanning;

  /// Greška primaoca sa servera (`toUserId`) ili iz QR koda (`code`).
  final String? error;

  /// Korisnik je promijenio pretragu ili izbor, pa stara greška više ne važi.
  final VoidCallback onEdited;

  @override
  ConsumerState<RecipientPicker> createState() => _RecipientPickerState();
}

class _RecipientPickerState extends ConsumerState<RecipientPicker> {
  // Tekst pretrage ostaje i kad je polje sakriveno izborom, pa "Promijeni" vraća pretragu kakva je bila
  final _query = TextEditingController();

  /// Tekst za koji se traže rezultati, poslije zakašnjenja.
  String _search = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _selectFavorite(FavoriteRecipientResponse favorite) {
    widget.onEdited();
    widget.onSelected(Recipient.fromFavorite(favorite));
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final favorites = widget.favorites;
    final favoritesError = widget.favoritesError;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected != null)
          _SelectedRecipient(
            recipient: selected,
            error: widget.error,
            onChange: () {
              widget.onEdited();
              // Pretraga se odgađa u polju, koje nestane čim je primalac izabran. Poslije X se zato rezultati traže
              // za tekst koji je ostao u polju
              setState(() => _search = _query.text.trim());
              widget.onSelected(null);
            },
          )
        else ...[
          SearchField(
            controller: _query,
            label: 'Primalac',
            hint: 'Ime, korisničko ime ili email',
            helper: 'Unesite od ${RecipientPicker.minQueryLength} do ${SearchDebounce.maxLength} znakova.',
            forceErrorText: widget.error,
            onChanged: (_) => widget.onEdited(),
            onSearch: (text) => setState(() => _search = text),
            // Upisano ime nije izbor: primalac je izabran tek dodirom na rezultat, omiljenog ili QR kod
            validator: (_) => 'Izaberite primaoca iz rezultata, omiljenih ili QR koda.',
            suffix: widget.scanning
                ? const Padding(
                    padding: EdgeInsets.all(AppConstants.spacingRow),
                    child: SizedBox.square(
                      dimension: AppConstants.iconSize,
                      child: CircularProgressIndicator(strokeWidth: AppConstants.borderWidthMedium),
                    ),
                  )
                : IconButton(
                    tooltip: 'Skeniraj QR kod',
                    icon: const Icon(LucideIcons.scanLine, size: AppConstants.iconSize),
                    onPressed: widget.onScan,
                  ),
          ),
          if (_search.length >= RecipientPicker.minQueryLength)
            _Results(query: _search, onSelected: widget.onSelected),
        ],
        // Omiljeni su ispod polja i kad je primalac izabran, pa se drugi bira jednim dodirom (1k)
        if (favorites.isNotEmpty) ...[
          const SizedBox(height: AppConstants.spacingRow),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final favorite in favorites)
                  _FavoriteAvatar(
                    favorite: favorite,
                    selected: selected?.userId == favorite.recipientUserId,
                    onTap: () => _selectFavorite(favorite),
                  ),
              ],
            ),
          ),
        ],
        if (favoritesError != null) ...[
          const SizedBox(height: AppConstants.spacingRow),
          InfoNote('Omiljeni primaoci se nisu učitali. $favoritesError'),
        ],
      ],
    );
  }
}

/// Rezultati pretrage ispod polja: do 10 korisnika, bez emaila.
class _Results extends ConsumerWidget {
  const _Results({required this.query, required this.onSelected});

  final String query;
  final ValueChanged<Recipient?> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingSM),
      child: switch (ref.watch(recipientSearchProvider(query))) {
        AsyncData(:final value) when value.isEmpty => Text('Nema korisnika za „$query”.', style: secondary),
        AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final recipient in value)
                _RecipientRow(
                  firstName: recipient.firstName,
                  lastName: recipient.lastName,
                  username: recipient.username,
                  photoKey: recipient.photoKey,
                  onTap: () => onSelected(Recipient.fromSearch(recipient)),
                ),
            ],
          ),
        // Greška pretrage s backenda (npr. preduga pretraga) je poruka polja `fts`, a ne opšta poruka
        AsyncError(:final error) => FieldNote(
            error: error is ApiException ? error.fieldError('fts') ?? error.message : ApiException.messageOf(error),
          ),
        _ => const SkeletonRow(),
      },
    );
  }
}

class _RecipientRow extends StatelessWidget {
  const _RecipientRow({
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.photoKey,
    required this.onTap,
  });

  final String firstName;
  final String lastName;
  final String username;
  final String? photoKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.radiusControl),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
        child: _RecipientSummary(
          firstName: firstName,
          lastName: lastName,
          photoKey: photoKey,
          subtitle: '@$username',
        ),
      ),
    );
  }
}

/// Avatar, ime i prezime, a ispod korisničko ime i ostalo što se zna o primaocu.
class _RecipientSummary extends StatelessWidget {
  const _RecipientSummary({
    required this.firstName,
    required this.lastName,
    required this.photoKey,
    required this.subtitle,
  });

  final String firstName;
  final String lastName;
  final String? photoKey;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        PhotoAvatar(photoKey: photoKey, firstName: firstName, lastName: lastName),
        const SizedBox(width: AppConstants.spacingRow),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$firstName $lastName', style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
              Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Omiljeni u redu ispod polja (1k): avatar 48 s inicijalima 14 i ime 12/16 ispod. Izabran je pun primarni.
class _FavoriteAvatar extends StatelessWidget {
  const _FavoriteAvatar({required this.favorite, required this.selected, required this.onTap});

  final FavoriteRecipientResponse favorite;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: AppConstants.spacingRow),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        child: SizedBox(
          width: AppConstants.favoriteTileWidth,
          child: Column(
            children: [
              PhotoAvatar(
                photoKey: favorite.photoKey,
                firstName: favorite.firstName,
                lastName: favorite.lastName,
                size: AppConstants.favoriteAvatarSize,
                initialsSize: AppConstants.favoriteInitialsSize,
                selected: selected,
              ),
              const SizedBox(height: AppConstants.favoriteNameGap),
              Text(
                favorite.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(color: context.torvinColors.neutralChip),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Izabran primalac (1k): red 56 s ivicom 2 primarne, avatar 32, ime i podnaslov, a X vraća pretragu. Nadimak se zna
/// samo iz omiljenih, a kartica samo iz QR koda.
class _SelectedRecipient extends StatelessWidget {
  const _SelectedRecipient({required this.recipient, required this.error, required this.onChange});

  final Recipient recipient;
  final String? error;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subtitle = ['@${recipient.username}', ?recipient.nickname, ?recipient.cardLabel].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Primalac', style: FieldNote.labelStyle(theme)),
        const SizedBox(height: AppConstants.spacingSM),
        Container(
          height: AppConstants.selectedRecipientHeight,
          // Desno je dugme X sa svojom dodirnom površinom, pa ono daje razmak do ivice
          padding: const EdgeInsetsDirectional.only(start: AppConstants.selectedRecipientPadding),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppConstants.radiusControl),
            border: Border.all(
              color: error != null ? scheme.error : scheme.primary,
              width: AppConstants.borderWidthMedium,
            ),
          ),
          child: Row(
            children: [
              PhotoAvatar(
                photoKey: recipient.photoKey,
                firstName: recipient.firstName,
                lastName: recipient.lastName,
                size: AppConstants.avatarSize,
                initialsSize: AppConstants.recipientInitialsSize,
              ),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipient.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FieldNote.captionStyle(theme),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Promijeni primaoca',
                icon: Icon(LucideIcons.x, size: AppConstants.iconSize, color: scheme.onSurfaceVariant),
                onPressed: onChange,
              ),
            ],
          ),
        ),
        FieldNote(error: error),
      ],
    );
  }
}
