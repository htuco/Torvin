import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/header_add_button.dart';
import '../../../app/widgets/initials_avatar.dart';
import '../../../app/widgets/photo_avatar.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/search_field.dart';
import '../../transactions/presentation/recipient_picker.dart';
import '../data/recipient_models.dart';
import '../data/recipient_providers.dart';
import 'nickname_dialog.dart';

/// Moji omiljeni primaoci s pretragom. "+" dodaje novog, a dodir na red nudi slanje novca, nadimak i uklanjanje.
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
    final action = await showTorvinSheet<_Action>(context, builder: (_) => _Actions(favorite: favorite));
    if (!mounted) {
      return;
    }
    switch (action) {
      case _Action.send:
        await context.push(AppRoutes.newTransaction, extra: Recipient.fromFavorite(favorite));
      case _Action.rename:
        await _rename(favorite);
      case _Action.remove:
        await _remove(favorite);
      case null:
        break;
    }
  }

  Future<void> _rename(FavoriteRecipientResponse favorite) async {
    final nickname = await showNicknameDialog(context, favorite);
    // Odustajanje ili isti nadimak kao prije: nema šta poslati
    if (nickname == null || nickname == (favorite.nickname ?? '')) {
      return;
    }
    await _run(
      () => ref
          .read(recipientsRepositoryProvider)
          .updateFavorite(favorite.id, nickname: nickname.isEmpty ? null : nickname),
      nickname.isEmpty ? 'Nadimak je uklonjen.' : 'Nadimak je sačuvan.',
      field: 'nickname',
    );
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
        // Sjena crvenog "+" izlazi ispod zaglavlja
        clipBehavior: Clip.none,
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
                _FavoriteRow(favorite: favorite, onTap: _busy ? null : () => _open(favorite)),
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

class _FavoriteRow extends StatelessWidget {
  const _FavoriteRow({required this.favorite, required this.onTap});

  final FavoriteRecipientResponse favorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final username = '@${favorite.username}';
    final subtitle = favorite.nickname == null ? username : '${favorite.fullName} · $username';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Row(
          children: [
            PhotoAvatar(photoUrl: favorite.photoUrl, firstName: favorite.firstName, lastName: favorite.lastName),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(favorite.displayName, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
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

enum _Action { send, rename, remove }

/// Radnje nad omiljenim, u sheetu.
class _Actions extends StatelessWidget {
  const _Actions({required this.favorite});

  final FavoriteRecipientResponse favorite;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget action(_Action value, IconData icon, String label, [Color? color]) => ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      onTap: () => Navigator.of(context).pop(value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHeader(title: favorite.displayName),
        action(_Action.send, LucideIcons.send, 'Pošalji novac'),
        action(_Action.rename, LucideIcons.pencil, 'Izmijeni nadimak'),
        action(_Action.remove, LucideIcons.trash2, 'Ukloni iz omiljenih', scheme.error),
      ],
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
          AsyncData(:final value) => Column(
            children: [
              for (final recipient in value)
                ListTile(
                  leading: InitialsAvatar(firstName: recipient.firstName, lastName: recipient.lastName),
                  title: Text('${recipient.firstName} ${recipient.lastName}'),
                  subtitle: Text('@${recipient.username}'),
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
