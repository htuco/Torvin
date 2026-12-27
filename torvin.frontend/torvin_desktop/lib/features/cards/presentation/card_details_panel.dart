import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/card_thumb.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/panel_paged_list.dart';
import '../../../shared/panel_transaction_row.dart';
import '../../../shared/system_admin.dart';
import '../../../shared/user_avatar.dart';
import '../data/card_providers.dart';
import '../data/card_transitions.dart';
import 'card_status_dialog.dart';
import 'card_top_up_dialog.dart';

/// Detalji odabrane kartice desno od tabele, po uzoru na profil korisnika (2d): podaci, dopuna i promjena statusa, a
/// ispod transakcije kartice i historija statusa u dva taba.
class CardDetailsPanel extends ConsumerWidget {
  const CardDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(cardDetailProvider(id));

    return switch (detail) {
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(
          child: _Details(card: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(cardDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details({required this.card, required this.onClose});

  final CardResponse card;
  final VoidCallback onClose;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  int _tab = 0;

  /// Dok se šifarnik čita prije dijaloga, drugi klik ne smije otvoriti još jedan.
  bool _opening = false;

  CardResponse get _card => widget.card;

  Future<void> _changeStatus() async {
    final List<CardStatusResponse> statuses;
    setState(() => _opening = true);
    try {
      statuses = await ref.read(cardStatusesProvider.future);
    } on ApiException catch (error) {
      // Sljedeći klik ponovo čita šifarnik
      ref.invalidate(cardStatusesProvider);
      if (mounted) {
        showTorvinSnackBar(context, 'Statusi nisu učitani. ${error.message}', isError: true);
      }
      return;
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
    if (!mounted) {
      return;
    }

    final notifier = ref.read(cardDetailProvider(_card.id).notifier);
    final outcome = await showCardStatusDialog(
      context,
      card: _card,
      statuses: statuses,
      onChange: (statusId, reason) => notifier.changeStatus(statusId: statusId, reason: reason),
    );
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, 'Status kartice ${_card.maskedNumber} je promijenjen.');
      case DecisionOutcome.failed:
        notifier.reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  Future<void> _topUp() async {
    final notifier = ref.read(cardDetailProvider(_card.id).notifier);
    final outcome = await showCardTopUpDialog(
      context,
      card: _card,
      onTopUp: (amountCents, reason) => notifier.topUp(amountCents: amountCents, reason: reason),
    );
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, 'Sredstva su dodana na karticu ${_card.maskedNumber}.');
      case DecisionOutcome.failed:
        // Dopuna je možda knjižena i kad odgovor nije stigao
        notifier.reload();
        ref.invalidate(cardTransactionsProvider);
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = _card.cardStatusCode == CardStatusCodes.active;
    final topUp = OutlinedButton.icon(
      style: PanelLinks.pairStyle,
      onPressed: active ? _topUp : null,
      icon: const Icon(LucideIcons.plus, size: AppConstants.detailsActionIconSize),
      label: const Text('Dodaj sredstva'),
    );
    final changeDisabled = CardTransitions.from(_card.cardStatusCode).isEmpty
        ? 'Zatvorena kartica ne može promijeniti status.'
        : _card.isBlockedBySystemAdmin && !ref.watch(isSystemAdminProvider)
        ? 'Karticu je blokirao administrator sistema, pa njen status mijenja samo on.'
        : null;
    final change = OutlinedButton.icon(
      style: PanelLinks.pairStyle,
      onPressed: changeDisabled == null && !_opening ? _changeStatus : null,
      icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.detailsActionIconSize),
      label: const Text('Promijeni status'),
    );
    // Dijalog i historija trebaju nazive statusa, pa se šifarnik drži dok je panel otvoren
    ref.watch(cardStatusesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppConstants.detailsPanelPadding),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CardThumb(card: _card),
                  const SizedBox(width: AppConstants.detailsPanelIconGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_card.label, style: theme.textTheme.titleLarge),
                        const SizedBox(height: AppConstants.spacingXS),
                        StatusChip(
                          label: _card.cardStatusName,
                          tone: CardAppearance.tone(_card.cardStatusCode),
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                  PanelCloseButton(onPressed: widget.onClose),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              InfoGrid(
                items: [
                  InfoItem.person('Vlasnik', _card.holderName, photoKey: _card.userPhotoKey),
                  InfoItem('Balans', MoneyFormatter.format(_card.balance, currency: _card.currencyCode), strong: true),
                  InfoItem('Tip', _card.cardTypeName),
                  InfoItem('Mreža', CardThumb.networkLabel(_card.network)),
                  InfoItem('Ističe', DateFormatter.cardExpiry(_card.expiresAt)),
                  InfoItem('Dodana', DateFormatter.date(_card.createdAt)),
                  if (_card.isDefault) const InfoItem('Prima novac', 'Podrazumijevana kartica vlasnika', wide: true),
                  if (_card.cardStatusCode == CardStatusCodes.blocked)
                    InfoItem(
                      'Blokadu postavio',
                      _card.isBlockedBySystemAdmin
                          ? SystemAdminStar.label
                          : _card.isBlockedByAdmin
                          ? 'Administrator'
                          : 'Vlasnik',
                      wide: true,
                      starred: _card.isBlockedBySystemAdmin,
                    ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              Row(
                children: [
                  Expanded(
                    child: active
                        ? topUp
                        : Tooltip(message: 'Sredstva se dodaju samo na aktivnu karticu.', child: topUp),
                  ),
                  const SizedBox(width: AppConstants.spacingSM),
                  Expanded(
                    child: DisabledReason(reason: changeDisabled, child: change),
                  ),
                ],
              ),
            ],
          ),
        ),
        PanelTabs(
          labels: const ['Transakcije', 'Historija statusa'],
          current: _tab,
          onChanged: (index) => setState(() => _tab = index),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.detailsPanelPadding,
            AppConstants.spacingRow,
            AppConstants.detailsPanelPadding,
            AppConstants.spacingMD,
          ),
          child: _tab == 0
              ? PanelPagedList(
                  key: const ValueKey('transactions'),
                  title: 'Transakcije nisu učitane',
                  empty: 'Kartica još nema transakcija.',
                  provider: (page) => cardTransactionsProvider((cardId: _card.id, page: page)),
                  row: (transaction) =>
                      PanelTransactionRow(transaction: transaction, sent: transaction.senderCardId == _card.id),
                )
              : PanelPagedList(
                  key: const ValueKey('history'),
                  title: 'Historija nije učitana',
                  empty: 'Status kartice još nije mijenjan.',
                  provider: (page) => cardHistoryProvider((cardId: _card.id, page: page)),
                  row: (change) => _StatusChangeRow(change: change),
                  // Historija čeka i šifarnik statusa, koji ekran drži u grešci dok se ne pročita ponovo
                  onRetry: () {
                    if (ref.read(cardStatusesProvider).hasError) {
                      ref.invalidate(cardStatusesProvider);
                    }
                  },
                ),
        ),
      ],
    );
  }
}

/// Promjena statusa: "Aktivna → Blokirana", ispod razlog, pa ko je i kada promijenio.
class _StatusChangeRow extends StatelessWidget {
  const _StatusChangeRow({required this.change});

  final CardStatusChange change;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodySmall;
    final secondary = text?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final who = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: change.actor),
          if (change.isActorSystemAdmin)
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(left: AppConstants.spacingXS),
                child: SystemAdminStar(),
              ),
            ),
          TextSpan(text: ' · ${DateFormatter.dateTimeComma(change.createdAt)}'),
        ],
      ),
      style: secondary,
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.colorScheme.surfaceContainerHigh)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Status je ostao isti samo kad je administrator preuzeo blokadu vlasnika
            change.from != null && change.from == change.to
                ? 'Administrator je preuzeo blokadu'
                // Dodavanje i izbor primarne kartice ne mijenjaju status, pa naslov kaže šta je urađeno
                : change.from == null || change.to == null
                ? change.action
                : [?change.from, ?change.to].join(' → '),
            style: text?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (change.description case final description?) Text(description, style: text),
          if (change.isSystem) who else PersonName(name: change.actor, photoKey: change.actorPhotoKey, child: who),
        ],
      ),
    );
  }
}
