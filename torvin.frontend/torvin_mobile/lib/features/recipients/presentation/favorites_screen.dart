import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/header_add_button.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/photo_avatar.dart';
import '../../../app/widgets/search_field.dart';
import '../../transactions/presentation/recipient_picker.dart';
import '../data/recipient_models.dart';
import '../data/recipient_providers.dart';
import 'favorite_contact.dart';

/// Moji omiljeni primaoci s pretragom. "+" dodaje novog, a dodir na red otvara kontakt karticu.
class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  String _fts = '';

  /// Dok izmjena ili brisanje traje, dugmad reda su onemogućena, da dvostruki dodir ne pošalje dva zahtjeva.
  bool _busy = false;

  /// Uspjeh ili poruka backenda (greška polja `field` kad je ima), pa osvježavanje i kad akcija ne uspije (zapis se
  /// mogao promijeniti).
  Future<void> _run(Future<void> Function() action, String success, {String? field}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        showTorvinSnackBar(context, success);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, (field == null ? null : error.fieldError(field)) ?? error.message, isError: true);
      }
    } finally {
      if (mounted) {
        refreshFavorites(ref);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _add() async {
    final recipient = await showTorvinSheet<RecipientResponse>(context, builder: (_) => const _AddFavorite());
    if (recipient != null && mounted) {
      await _run(
        () => ref.read(recipientsRepositoryProvider).addFavorite(recipient.userId),
        'Dodano u omiljene: ${recipient.firstName} ${recipient.lastName}.',
        field: 'recipientUserId',
      );
    }
  }

  Future<void> _open(FavoriteRecipientResponse favorite) async {
    // Toast bi ispod zatamnjenja bio jedva vidljiv, pa se potvrda pokaže kad se kartica zatvori
    String? renamed;
    var nickname = favorite.nickname;
    final action = await showFavoriteContact(
      context,
      favorite: favorite,
      onRename: (value) async {
        await _rename(favorite, value);
        nickname = value;
        renamed = value == null ? 'Nadimak je uklonjen.' : 'Nadimak je sačuvan.';
      },
    );
    if (!mounted) {
      return;
    }
    switch (action) {
      case ContactAction.send:
        await context.push(AppRoutes.newTransaction, extra: Recipient.withNickname(favorite, nickname));
      case ContactAction.request:
        await context.push(AppRoutes.newMoneyRequest, extra: Recipient.withNickname(favorite, nickname));
      case ContactAction.remove:
        await _remove(favorite);
      case null:
        if (renamed case final message?) {
          showTorvinSnackBar(context, message);
        }
    }
  }

  /// Lista se osvježi i kad izmjena ne uspije, jer se zapis mogao promijeniti. Grešku pokazuje kontakt kartica.
  Future<void> _rename(FavoriteRecipientResponse favorite, String? nickname) async {
    try {
      await ref.read(recipientsRepositoryProvider).updateFavorite(favorite.id, nickname: nickname);
    } finally {
      if (mounted) {
        refreshFavorites(ref);
      }
    }
  }

  Future<void> _remove(FavoriteRecipientResponse favorite) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.trash2,
      title: 'Ukloniti iz omiljenih?',
      message: '${favorite.fullName} više neće biti na listi omiljenih. Novac i dalje možete slati pretragom.',
      confirmLabel: 'Ukloni',
    );
    if (confirmed) {
      await _run(
        () => ref.read(recipientsRepositoryProvider).deleteFavorite(favorite.id),
        'Uklonjeno iz omiljenih: ${favorite.fullName}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoriteListProvider(_fts));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Omiljeni primaoci'),
        actions: [HeaderAddButton(tooltip: 'Dodaj primaoca', onPressed: _busy ? null : _add)],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.spacingLG,
              0,
              AppConstants.spacingLG,
              AppConstants.spacingMD,
            ),
            child: SearchField.list(
              hint: 'Nadimak, ime ili korisničko ime',
              onSearch: (text) => setState(() => _fts = text),
            ),
          ),
          Expanded(
            child: favorites.when(
              loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
              error: (error, _) => ErrorState.screen(
                title: 'Omiljeni se nisu učitali',
                message: ApiException.messageOf(error),
                onRetry: () => ref.invalidate(favoriteListProvider(_fts)),
              ),
              data: (page) => page.items.isEmpty ? _empty() : _list(page),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty() => _fts.isEmpty
      ? const EmptyState.screen(
          icon: LucideIcons.star,
          title: 'Nemate omiljenih primalaca',
          message: 'Dodajte ga dugmetom + ili iz detalja transakcije.',
        )
      : EmptyState.screen(
          icon: LucideIcons.searchX,
          title: 'Nema rezultata',
          message: 'Nema omiljenih primalaca za „$_fts”.',
        );

  Widget _list(PagedList<FavoriteRecipientResponse> page) {
    return LoadMoreListener(
      onLoadMore: () => ref.read(favoriteListProvider(_fts).notifier).loadMore(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          0,
          AppConstants.spacingLG,
          AppConstants.spacingLG,
        ).withBottomInset(context),
        children: [
          DetailsPanel.list(
            children: [
              for (final favorite in page.items)
                _PersonRow(
                  avatar: PhotoAvatar(
                    photoKey: favorite.photoKey,
                    firstName: favorite.firstName,
                    lastName: favorite.lastName,
                    size: AppConstants.listIconBox,
                  ),
                  title: favorite.displayName,
                  subtitle: favorite.nickname == null
                      ? '@${favorite.username}'
                      : '${favorite.fullName} · @${favorite.username}',
                  onTap: _busy ? null : () => _open(favorite),
                ),
            ],
          ),
          PagedListFooter(
            page: page,
            title: 'Ostali primaoci se nisu učitali',
            onRetry: () => ref.read(favoriteListProvider(_fts).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}

/// Red osobe: avatar, ime i podnaslov. Isti je u listi omiljenih i u pretrazi za dodavanje.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.avatar, required this.title, required this.subtitle, required this.onTap});

  final Widget avatar;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
                  Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, size: AppConstants.iconSize, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
      TorvinCloseButton(onPressed: () => Navigator.of(context).pop()),
    ],
  );
}

/// Pretraga korisnika za dodavanje u omiljene. Vraća izabranog.
class _AddFavorite extends ConsumerStatefulWidget {
  const _AddFavorite();

  @override
  ConsumerState<_AddFavorite> createState() => _AddFavoriteState();
}

class _AddFavoriteState extends ConsumerState<_AddFavorite> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final results = _search.length < RecipientPicker.minQueryLength ? null : ref.watch(recipientSearchProvider(_search));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppConstants.spacingRow,
      children: [
        const _SheetHeader(title: 'Dodaj primaoca'),
        SearchField.list(
          hint: 'Ime, korisničko ime ili email',
          onSearch: (text) => setState(() => _search = text),
        ),
        switch (results) {
          null => const InfoNote.plain('Unesite najmanje ${RecipientPicker.minQueryLength} znaka.'),
          AsyncData(:final value) when value.isEmpty => InfoNote.plain('Nema korisnika za „$_search”.'),
          AsyncData(:final value) => DetailsPanel.list(
            children: [
              for (final recipient in value)
                _PersonRow(
                  avatar: PhotoAvatar(
                    photoKey: recipient.photoKey,
                    firstName: recipient.firstName,
                    lastName: recipient.lastName,
                  ),
                  title: '${recipient.firstName} ${recipient.lastName}',
                  subtitle: '@${recipient.username}',
                  onTap: () => Navigator.of(context).pop(recipient),
                ),
            ],
          ),
          AsyncError(:final error) => FieldNote(
            error: error is ApiException ? error.fieldError('fts') ?? error.message : ApiException.messageOf(error),
          ),
          _ => const SkeletonRow(),
        },
      ],
    );
  }
}
