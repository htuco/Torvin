import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filter_chips.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../transactions/data/transaction_providers.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../data/card_providers.dart';
import '../data/cards_repository.dart';
import 'card_actions.dart';
import 'move_balance_dialog.dart';
import 'report_card_dialog.dart';
import 'virtual_card_view.dart';

/// Detalji kartice, master-details s listom: kartica, akcije, podaci i historija te kartice.
class CardDetailsScreen extends ConsumerStatefulWidget {
  const CardDetailsScreen({super.key, required this.cardId});

  final int cardId;

  @override
  ConsumerState<CardDetailsScreen> createState() => _CardDetailsScreenState();
}

class _CardDetailsScreenState extends ConsumerState<CardDetailsScreen> {
  /// Sadržaj je 4 ispod zaglavlja i 24 od ivica (1g), i dok se učitava.
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingLG,
  );

  /// Dok akcija traje, pločice su onemogućene, da dvostruki dodir ne pošalje dva zahtjeva.
  bool _busy = false;

  /// Filter historije: poslano, primljeno ili sve (`null`).
  TransactionDirection? _direction;

  CardHistory get _history => (cardId: widget.cardId, direction: _direction);

  CardsRepository get _repository => ref.read(cardsRepositoryProvider);

  /// Poslije akcije se osvježe i kartica i lista, i kad akcija ne uspije, jer se stanje možda promijenilo u
  /// međuvremenu (npr. administrator je blokirao karticu).
  Future<void> _run(Future<CardResponse> Function() action, String Function(CardResponse card) success) async {
    setState(() => _busy = true);
    try {
      final card = await action();
      if (mounted) {
        showTorvinSnackBar(context, success(card));
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        refreshCards(ref, cardId: widget.cardId);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _block(CardResponse card) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.lock,
      title: 'Blokirati karticu ${card.maskedNumber}?',
      message: 'Blokirana kartica ne može slati ni primati novac. Deblokirati je možete kad god želite.',
      confirmLabel: 'Blokiraj',
    );
    if (confirmed) {
      await _run(() => _repository.block(card.id), (c) => 'Kartica ${c.maskedNumber} je blokirana.');
    }
  }

  /// Otkazana kartica više nema akcija, pa se ekran poslije uspjeha zatvara, kao poslije aktivacije. Poslije greške
  /// ostaje, uz poruku servera i osvježene podatke.
  Future<void> _cancel(CardResponse card) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.circleX,
      title: 'Otkazati dodavanje kartice ${card.maskedNumber}?',
      message: 'Kartica se zatvara i više se ne može aktivirati. Istu karticu možete ponovo dodati.',
      confirmLabel: 'Otkaži dodavanje',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      final cancelled = await _repository.cancel(card.id);
      if (!mounted) {
        return;
      }
      refreshCards(ref, cardId: widget.cardId);
      showTorvinSnackBar(context, 'Dodavanje kartice ${cancelled.maskedNumber} je otkazano.');
      context.pop();
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
        refreshCards(ref, cardId: widget.cardId);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _unblock(CardResponse card) =>
      _run(() => _repository.unblock(card.id), (c) => 'Kartica ${c.maskedNumber} je deblokirana.');

  Future<void> _report(CardResponse card) async {
    final report = await showReportCardDialog(context, card);
    if (report == null) {
      return;
    }
    final reason = report.reason == CardReportReason.lost ? 'izgubljena' : 'ukradena';
    await _run(
      () => _repository.report(card.id, reason: report.reason, note: report.note),
      (c) => 'Kartica ${c.maskedNumber} je prijavljena kao $reason.',
    );
  }

  /// Balans ide na izabranu karticu. Poslije se osvježi i historija (novi red), i kad ne uspije, kao kod ostalih
  /// akcija.
  Future<void> _moveBalance(CardResponse card, List<CardResponse> targets) async {
    final targetId = await showMoveBalanceDialog(context, card, targets);
    if (targetId == null || !mounted) {
      return;
    }
    final target = targets.firstWhere((t) => t.id == targetId);
    final amount = MoneyFormatter.format(card.balance, currency: card.currencyCode);
    setState(() => _busy = true);
    try {
      await _repository.moveBalance(card.id, toCardId: targetId);
      if (mounted) {
        showTorvinSnackBar(context, 'Prebačeno $amount na karticu ${target.maskedNumber}.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.fieldError('toCardId') ?? error.message, isError: true);
      }
    } finally {
      if (mounted) {
        refreshTransactions(ref, cardId: widget.cardId);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Kartica i historija se traže paralelno, jer obje zavise samo od ID-a iz rute
    final card = ref.watch(cardProvider(widget.cardId));
    final history = ref.watch(cardTransactionsProvider(_history));
    return Scaffold(
      appBar: AppBar(title: Text(card.value?.displayName ?? 'Kartica')),
      body: card.when(
        // Kartica veličine kartice iz paketa i redovi ispod
        loading: () => const SkeletonList(
          blocks: 1,
          blockWidth: AppConstants.carouselCardWidth,
          blockHeight: AppConstants.packageCardHeight,
          padding: _padding,
        ),
        error: (error, _) => ErrorState.screen(
          title: 'Kartica se nije učitala',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(cardProvider(widget.cardId)),
        ),
        data: (card) => _details(card, history),
      ),
    );
  }

  Widget _details(CardResponse card, AsyncValue<PagedList<TransactionResponse>> history) {
    // Ciljne kartice se traže samo kad se balans može prebaciti: moje aktivne kartice iste valute
    final activeCards = canMoveBalance(card.cardStatusCode, card.balance) ? ref.watch(activeCardsProvider) : null;
    final targets = activeCards?.value?.where((c) => c.currencyCode == card.currencyCode).toList();
    final actions = cardActionsFor(
      card.cardStatusCode,
      blockedByAdmin: card.isBlockedByAdmin,
      balance: card.balance,
      currencyCode: card.currencyCode,
      // Dok se ciljne kartice učitavaju, dugme je samo onemogućeno, bez razloga koji možda ne važi
      hasTargetCard: targets == null || targets.isNotEmpty,
    );
    final moveState = actions[CardAction.moveBalance];
    // "Dodaj karticu" uz razlog prebacivanja poštuje granicu otvorenih kartica, kao lista kartica. Dok broj nije
    // poznat, dugme je dostupno, a granicu i dalje čuva server
    final limitReached =
        moveState?.reason != null && (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;
    // Razlog prebacivanja stoji uz njegovo dugme, a ostali ispod reda pločica
    final reasons = {
      for (final entry in actions.entries)
        if (entry.key != CardAction.moveBalance) ?entry.value.reason,
    };

    VoidCallback? when(CardAction action, VoidCallback onTap) =>
        !_busy && (actions[action]?.enabled ?? false) ? onTap : null;

    final blockTile = actions.containsKey(CardAction.unblock)
        ? _ActionTile(
            icon: LucideIcons.lockOpen,
            label: 'Deblokiraj',
            onTap: when(CardAction.unblock, () => _unblock(card)),
          )
        : _ActionTile(icon: LucideIcons.lock, label: 'Blokiraj', onTap: when(CardAction.block, () => _block(card)));

    return LoadMoreListener(
      onLoadMore: () => ref.read(cardTransactionsProvider(_history).notifier).loadMore(),
      child: ListView(
        padding: _padding.withBottomInset(context),
        children: [
          VirtualCardView(card: card),
          if (moveState != null) ...[
            const SizedBox(height: AppConstants.detailsBlockGap),
            FilledButton.icon(
              onPressed: targets != null && targets.isNotEmpty
                  ? when(CardAction.moveBalance, () => _moveBalance(card, targets))
                  : null,
              icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.iconSize),
              label: const Text('Prebaci balans'),
            ),
            if (activeCards?.hasError ?? false) ...[
              const SizedBox(height: AppConstants.spacingSM),
              InfoNote('Kartice za prebacivanje se nisu učitale. ${ApiException.messageOf(activeCards!.error!)}'),
            ],
            if (moveState.reason case final reason?) ...[
              const SizedBox(height: AppConstants.spacingSM),
              InfoNote(reason),
              TextButton.icon(
                onPressed: limitReached ? null : () => context.push(AppRoutes.newCard),
                icon: const Icon(LucideIcons.plus, size: AppConstants.iconSize),
                label: const Text('Dodaj karticu'),
              ),
              if (limitReached) const InfoNote(tooManyCardsMessage),
            ],
          ],
          if (actions.containsKey(CardAction.activate)) ...[
            const SizedBox(height: AppConstants.detailsBlockGap),
            FilledButton.icon(
              onPressed: when(CardAction.activate, () => context.push(AppRoutes.activateCard(card.id))),
              icon: const Icon(LucideIcons.mailCheck, size: AppConstants.iconSize),
              label: const Text('Aktiviraj karticu'),
            ),
          ],
          if (actions.containsKey(CardAction.cancel)) ...[
            const SizedBox(height: AppConstants.spacingSM),
            // Tekstualno dugme 44 ispod punog, kao "Uredi" u 1l
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: when(CardAction.cancel, () => _cancel(card)),
              icon: const Icon(LucideIcons.x, size: AppConstants.iconSize),
              label: const Text('Otkaži dodavanje'),
            ),
          ],
          const SizedBox(height: AppConstants.detailsBlockGap),
          // Pločice su iste visine i kad se labela prelomi, kao ćelije mreže u 1g
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: blockTile),
                const SizedBox(width: AppConstants.spacingSM),
                Expanded(
                  child: _ActionTile(
                    icon: LucideIcons.triangleAlert,
                    label: 'Prijavi',
                    destructive: true,
                    onTap: when(CardAction.report, () => _report(card)),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingSM),
                Expanded(
                  child: _ActionTile(
                    icon: LucideIcons.qrCode,
                    label: 'QR za primanje',
                    onTap: when(CardAction.receive, () => context.push(AppRoutes.receiveCode(card.id))),
                  ),
                ),
              ],
            ),
          ),
          for (final reason in reasons) ...[const SizedBox(height: AppConstants.spacingSM), InfoNote(reason)],
          const SizedBox(height: AppConstants.detailsBlockGap),
          const SectionHeader(title: 'Podaci'),
          const SizedBox(height: AppConstants.spacingRow),
          _CardAttributes(card: card),
          const SizedBox(height: AppConstants.detailsBlockGap),
          const SectionHeader(title: 'Historija'),
          const SizedBox(height: AppConstants.spacingRow),
          FilterChips<TransactionDirection?>(
            options: const [
              ('Sve', null),
              ('Primljeno', TransactionDirection.received),
              ('Poslano', TransactionDirection.sent),
            ],
            selected: _direction,
            onSelected: (direction) => setState(() => _direction = direction),
          ),
          const SizedBox(height: AppConstants.spacingRow),
          history.when(
            loading: () => const SkeletonPanel(),
            error: (error, _) => ErrorState(
              title: 'Historija se nije učitala',
              message: ApiException.messageOf(error),
              onRetry: () => ref.invalidate(cardTransactionsProvider(_history)),
            ),
            data: (page) => page.items.isEmpty
                ? EmptyState(
                    icon: LucideIcons.inbox,
                    title: switch (_direction) {
                      TransactionDirection.sent => 'Nema poslanih transakcija',
                      TransactionDirection.received => 'Nema primljenih transakcija',
                      null => 'Još nema transakcija',
                    },
                    message: 'Kada pošaljete ili primite novac, pojaviće se ovdje.',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DetailsPanel.list(
                        children: [
                          for (final transaction in page.items)
                            TransactionTile(
                              transaction: transaction,
                              inCardHistory: true,
                              onTap: () => context.push(AppRoutes.transactionDetails(transaction.id)),
                            ),
                        ],
                      ),
                      PagedListFooter(
                        page: page,
                        title: 'Starije transakcije se nisu učitale',
                        onRetry: () => ref.read(cardTransactionsProvider(_history).notifier).loadMore(),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Pločica akcije u detaljima. Onemogućena pločica je siva i ne reaguje, a razlog stoji ispod reda pločica.
class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.onTap, this.destructive = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = onTap != null;
    // Onemogućena pločica ima ikonu `subdued`, kao brze akcije na Početnoj
    final iconColor = !enabled ? context.torvinColors.subdued : (destructive ? scheme.error : scheme.primary);
    final textColor = !enabled ? scheme.onSurfaceVariant : (destructive ? scheme.error : scheme.onSurface);

    // Sjena kartice iz DS-a (1g)
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(AppConstants.radiusCard)),
        boxShadow: [AppConstants.cardShadow],
      ),
      child: Material(
        color: enabled ? scheme.surfaceContainerLowest : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
          side: BorderSide(color: scheme.outline),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingRow, horizontal: AppConstants.spacingSM),
            child: Column(
              children: [
                Icon(icon, size: AppConstants.actionTileIconSize, color: iconColor),
                const SizedBox(height: AppConstants.spacingSM),
                // 13/16, 500 (1g)
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: FieldNote.labelStyle(theme)?.copyWith(color: textColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Atributi kartice u dvije kolone, labela s ikonom lijevo i vrijednost desno. ID se ne prikazuje.
class _CardAttributes extends StatelessWidget {
  const _CardAttributes({required this.card});

  final CardResponse card;

  @override
  Widget build(BuildContext context) {
    return DetailsPanel(
      children: [
        if (card.name != null) DetailsRow.text(icon: LucideIcons.tag, label: 'Naziv', text: card.name!),
        DetailsRow.text(icon: LucideIcons.creditCard, label: 'Tip', text: card.cardTypeName),
        DetailsRow.text(icon: LucideIcons.banknote, label: 'Valuta', text: card.currencyCode),
        DetailsRow(
          icon: LucideIcons.activity,
          label: 'Status',
          value: StatusChip(label: card.cardStatusName, tone: CardAppearance.tone(card.cardStatusCode)),
        ),
        DetailsRow.text(icon: LucideIcons.calendar, label: 'Važi do', text: DateFormatter.cardExpiry(card.expiresAt)),
        DetailsRow.text(icon: LucideIcons.user, label: 'Vlasnik', text: card.holderName),
        DetailsRow.text(icon: LucideIcons.calendarPlus, label: 'Dodana', text: DateFormatter.date(card.createdAt)),
        DetailsRow.text(icon: LucideIcons.star, label: 'Primarna za primanje', text: card.isDefault ? 'Da' : 'Ne'),
      ],
    );
  }
}
