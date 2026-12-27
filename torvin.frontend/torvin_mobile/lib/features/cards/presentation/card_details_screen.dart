import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../transactions/data/transaction_providers.dart';
import '../../transactions/presentation/history_row.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../data/card_movement.dart';
import '../data/card_providers.dart';
import '../data/cards_repository.dart';
import 'card_actions.dart';
import 'card_opening.dart';
import 'move_balance_dialog.dart';
import 'own_transfer_dialog.dart';
import 'report_card_dialog.dart';
import 'virtual_card_view.dart';

/// Detalji kartice, master-details s listom: kartica, akcije, podaci i historija te kartice.
class CardDetailsScreen extends ConsumerStatefulWidget {
  const CardDetailsScreen({super.key, required this.cardId, this.opened});

  final int cardId;

  /// Kartica iz liste ili s Početne. Bez nje (npr. iz notifikacije) detalji prvo pokažu skeleton.
  final OpenedCard? opened;

  @override
  ConsumerState<CardDetailsScreen> createState() => _CardDetailsScreenState();
}

class _CardDetailsScreenState extends ConsumerState<CardDetailsScreen> {
  /// Sadržaj je 4 ispod zaglavlja i 24 od ivica (1g), i dok se učitava.
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.cardDetailsTop,
    AppConstants.spacingLG,
    AppConstants.spacingLG,
  );

  /// Dok akcija traje, pločice su onemogućene, da dvostruki dodir ne pošalje dva zahtjeva.
  bool _busy = false;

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
      message:
          'Blokirana kartica ne može slati ni primati novac, a aktivni trajni nalozi s nje se pauziraju. Deblokirati je '
          'možete kad god želite.',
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

  Future<void> _setPrimary(CardResponse card) => _run(
    () => _repository.setDefault(card.id),
    (c) => 'Kartica ${c.maskedNumber} je sada primarna za primanje.',
  );

  Future<void> _copyNumber(CardResponse card) async {
    await Clipboard.setData(ClipboardData(text: card.last4Digits));
    if (mounted) {
      showTorvinSnackBar(context, 'Zadnje 4 cifre su kopirane.');
    }
  }

  void _seeAll(CardResponse card) {
    ref.read(requestedCardFilterProvider.notifier).request(card.id);
    context.go(AppRoutes.transactions);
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

  /// Dijalog sam šalje i pokazuje grešku. I poslije odustajanja se stanje čita ponovo, jer je greška mogla značiti da se
  /// kartica u međuvremenu promijenila.
  Future<void> _ownTransfer(CardResponse card, List<CardResponse> targets) async {
    final message = await showOwnTransferDialog(
      context,
      card: card,
      targets: targets,
      onTransfer: (toCardId, amountCents) =>
          _repository.transferToOwnCard(card.id, toCardId: toCardId, amountCents: amountCents),
    );
    if (!mounted) {
      return;
    }
    refreshTransactions(ref, cardId: widget.cardId);
    if (message != null) {
      showTorvinSnackBar(context, message);
    }
  }

  /// Šifarnik statusa ostaje u kešu i s greškom, pa se i on čita ponovo, inače bi se ista greška ponavljala.
  void _reloadTargetCards() {
    if (ref.read(cardStatusesProvider).hasError) {
      ref.invalidate(cardStatusesProvider);
    }
    ref.invalidate(activeCardsProvider);
  }

  @override
  Widget build(BuildContext context) {
    // Kartica i historija se traže paralelno, jer obje zavise samo od ID-a iz rute
    final card = ref.watch(cardProvider(widget.cardId));
    final history = ref.watch(cardMovementsProvider(widget.cardId));
    // Kartica iz liste se vidi odmah, dok svježa ne stigne
    final opened = widget.opened?.card;
    final type = (card.value ?? opened)?.cardTypeName;
    return Scaffold(
      appBar: AppBar(title: Text(type == null ? 'Kartica' : '$type kartica')),
      body: card.when(
        loading: () => opened == null
            ? const SkeletonList(rows: 0, top: _DetailsSkeleton(), padding: _padding)
            : _details(opened, history, fresh: false),
        error: (error, _) => ErrorState.screen(
          title: 'Kartica se nije učitala',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(cardProvider(widget.cardId)),
        ),
        data: (card) => _details(card, history),
      ),
    );
  }

  /// Dok je kartica još ona iz liste ([fresh] je `false`), balans se ne prebacuje, jer je iznos možda star.
  Widget _details(CardResponse card, AsyncValue<List<CardMovement>> history, {bool fresh = true}) {
    // Ciljne kartice se traže samo kad se novac može prebaciti: moje druge aktivne kartice iste valute
    final canTransfer = card.cardStatusCode == CardStatusCodes.active && card.balance > 0;
    final activeCards = canTransfer || canMoveBalance(card.cardStatusCode, card.balance)
        ? ref.watch(activeCardsProvider)
        : null;
    final targets = activeCards?.value
        ?.where((c) => c.id != card.id && c.currencyCode == card.currencyCode)
        .toList();
    final actions = cardActionsFor(
      card.cardStatusCode,
      blockedByAdmin: card.isBlockedByAdmin,
      balance: card.balance,
      currencyCode: card.currencyCode,
      // Dok se ciljne kartice učitavaju, dugme je samo onemogućeno, bez razloga koji možda ne važi
      hasTargetCard: targets == null || targets.isNotEmpty,
    );
    final moveState = actions[CardAction.moveBalance];
    final transferState = actions[CardAction.ownTransfer];
    final cardsError = switch (activeCards?.error) {
      final error? => _TargetCardsError(message: ApiException.messageOf(error), onRetry: _reloadTargetCards),
      null => null,
    };
    // "Dodaj karticu" uz razlog prebacivanja poštuje granicu otvorenih kartica, kao lista kartica. Dok broj nije
    // poznat, dugme je dostupno, a granicu i dalje čuva server
    final limitReached =
        moveState?.reason != null && (ref.watch(openCardCountProvider).value ?? 0) >= maxOpenCards;
    // Razlog prebacivanja stoji uz njegovo dugme, a ostali ispod reda pločica
    final reasons = {
      for (final entry in actions.entries)
        if (entry.key != CardAction.moveBalance && entry.key != CardAction.ownTransfer) ?entry.value.reason,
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

    final place = widget.opened?.from;
    var index = 0;
    final face = VirtualCardView.face(card);
    final sections = [
      const SizedBox(height: AppConstants.detailsBlockGap),
      _Available(card: card),
      if (moveState != null) ...[
        const SizedBox(height: AppConstants.detailsBlockGap),
        FilledButton.icon(
          onPressed: fresh && targets != null && targets.isNotEmpty
              ? when(CardAction.moveBalance, () => _moveBalance(card, targets))
              : null,
          icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.iconSize),
          label: const Text('Prebaci balans'),
        ),
        if (cardsError != null) ...[const SizedBox(height: AppConstants.spacingSM), cardsError],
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
      // Tri jednake kolone, i kad se labela prelomi
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppConstants.spacingSM,
        children: [
          Expanded(
            child: _ActionTile(
              icon: LucideIcons.qrCode,
              label: 'QR za primanje',
              onTap: when(CardAction.receive, () => context.push(AppRoutes.receiveCode(card.id))),
            ),
          ),
          Expanded(child: blockTile),
          Expanded(
            child: _ActionTile(
              icon: LucideIcons.triangleAlert,
              label: 'Prijavi gubitak',
              destructive: true,
              onTap: when(CardAction.report, () => _report(card)),
            ),
          ),
        ],
      ),
      for (final reason in reasons) ...[const SizedBox(height: AppConstants.spacingSM), InfoNote(reason)],
      if (transferState != null) ...[
        const SizedBox(height: AppConstants.detailsBlockGap),
        OutlinedButton.icon(
          onPressed: fresh && targets != null && targets.isNotEmpty
              ? when(CardAction.ownTransfer, () => _ownTransfer(card, targets))
              : null,
          icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.iconSize),
          label: const Text('Prebaci na drugu karticu'),
        ),
        if (transferState.reason case final reason?) ...[
          const SizedBox(height: AppConstants.spacingSM),
          InfoNote(reason),
        ],
        if (cardsError != null) ...[const SizedBox(height: AppConstants.spacingSM), cardsError],
      ],
      const SizedBox(height: AppConstants.detailsBlockGap),
      _PrimarySwitch(card: card, onSelected: _busy ? null : () => _setPrimary(card)),
      const SizedBox(height: AppConstants.cardSectionGap),
      const SectionHeader(title: 'Podaci'),
      const SizedBox(height: AppConstants.cardSectionTitleGap),
      _CardAttributes(card: card, onCopy: () => _copyNumber(card)),
      const SizedBox(height: AppConstants.cardSectionGap),
      SectionHeader(title: 'Transakcije s ove kartice', onSeeAll: () => _seeAll(card)),
      const SizedBox(height: AppConstants.cardSectionTitleGap),
      history.when(
        loading: () => const SkeletonPanel(),
        error: (error, _) => ErrorState(
          title: 'Transakcije se nisu učitale',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(cardMovementsProvider(widget.cardId)),
        ),
        data: (movements) => movements.isEmpty
            ? const EmptyState(
                icon: LucideIcons.inbox,
                title: 'Još nema transakcija',
                message: 'Kada pošaljete ili primite novac, pojaviće se ovdje.',
              )
            : DetailsPanel.list(
                children: [
                  for (final movement in movements)
                    switch (movement) {
                      CardTransaction(:final transaction) => TransactionTile(
                        transaction: transaction,
                        inCardHistory: true,
                        onTap: () => context.push(AppRoutes.transactionDetails(transaction.id)),
                      ),
                      CardSavings() => _SavingsRow(savings: movement),
                    },
                ],
              ),
      ),
    ];
    return ListView(
      padding: _padding.withBottomInset(context),
      children: [
        if (place == null) face else CardHero(card: card, place: place, child: face),
        for (final section in sections)
          if (place == null || section is SizedBox) section else CardSectionRise(index: index++, child: section),
      ],
    );
  }
}

/// Oblik detalja dok se učitavaju: kartica, stanje i tri akcije.
class _DetailsSkeleton extends StatelessWidget {
  const _DetailsSkeleton();

  static const Widget _line = SkeletonBlock(
    width: AppConstants.cardActionSkeletonWidth,
    height: AppConstants.skeletonLineHeight,
    radius: AppConstants.radiusGrid,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppConstants.cardFaceMaxWidth),
            child: const AspectRatio(
              aspectRatio: TorvinCard.aspectRatio,
              child: SkeletonBlock(radius: AppConstants.cardFaceRadius),
            ),
          ),
        ),
        const SizedBox(height: AppConstants.detailsBlockGap),
        const SizedBox(
          height: AppConstants.availableHeight,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBlock(
              width: AppConstants.walletSummarySkeletonWidth,
              height: AppConstants.availableAmountSize,
              radius: AppConstants.radiusGrid,
            ),
          ),
        ),
        const SizedBox(height: AppConstants.detailsBlockGap),
        Row(
          spacing: AppConstants.spacingSM,
          children: [
            for (var i = 0; i < 3; i++)
              const Expanded(
                child: Column(
                  spacing: AppConstants.spacingSM,
                  children: [
                    SkeletonBlock(width: AppConstants.quickActionSize, height: AppConstants.quickActionSize),
                    _line,
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Uplata na cilj štednje ili povlačenje s njega, među transakcijama kartice. Obrisan cilj se ne otvara.
class _SavingsRow extends StatelessWidget {
  const _SavingsRow({required this.savings});

  final CardSavings savings;

  @override
  Widget build(BuildContext context) {
    final goalId = savings.savingsGoalId;
    return HistoryRow(
      title: 'Štednja: ${savings.goalName}',
      subtitle: HistoryRow.dateTime(savings.createdAt),
      amount: savings.signedAmount,
      currency: savings.currencyCode,
      avatar: (color) => Icon(LucideIcons.piggyBank, size: AppConstants.listIconSize, color: color),
      onTap: goalId == null ? null : () => context.push(AppRoutes.savingsGoalDetails(goalId)),
    );
  }
}

/// Druge moje kartice se nisu učitale, pa se ne zna može li se novac prebaciti.
class _TargetCardsError extends StatelessWidget {
  const _TargetCardsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InfoNote('Kartice za prebacivanje se nisu učitale. $message'),
      TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(LucideIcons.rotateCcw, size: AppConstants.iconSize),
        label: const Text('Pokušaj ponovo'),
      ),
    ],
  );
}

/// "Raspoloživo" i iznos lijevo, a status desno.
class _Available extends StatelessWidget {
  const _Available({required this.card});

  final CardResponse card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Raspoloživo',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              MoneyText(
                card.balance,
                currency: card.currencyCode,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: AppConstants.availableAmountSize,
                  height: AppConstants.availableAmountLineHeight / AppConstants.availableAmountSize,
                ),
                currencySize: AppConstants.availableCurrencySize,
              ),
            ],
          ),
        ),
        StatusChip(label: card.cardStatusName, tone: CardAppearance.tone(card.cardStatusCode)),
      ],
    );
  }
}

/// Primarna kartica prima novac poslan korisniku. Može se samo uključiti: gasi se uključivanjem druge kartice.
class _PrimarySwitch extends StatelessWidget {
  const _PrimarySwitch({required this.card, required this.onSelected});

  final CardResponse card;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = card.cardStatusCode == CardStatusCodes.active;
    // Server bira primarnu samo među aktivnim karticama u valuti uplate, pa tekst kaže valutu
    final incoming = 'Uplate u ${card.currencyCode} idu na ovu karticu';
    final hint = switch ((card.isDefault, active)) {
      (true, true) => '$incoming. Da je promijenite, uključite drugu karticu.',
      (true, false) when card.cardStatusCode == CardStatusCodes.expired =>
        'Bila je primarna, ali je istekla. Uključite drugu karticu, a dotle uplate idu na neku od aktivnih.',
      (true, false) => 'Primarna je, ali dok nije aktivna uplate idu na drugu karticu.',
      (false, true) => incoming,
      (false, false) => 'Samo aktivna kartica može biti primarna.',
    };

    return DetailsPanel(
      children: [
        Padding(
          // S paddingom panela daje 14, kao u dizajnu
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.primarySwitchPadding),
          child: Row(
            spacing: AppConstants.spacingRow,
            children: [
              Container(
                width: AppConstants.primaryIconBox,
                height: AppConstants.primaryIconBox,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                ),
                child: Icon(LucideIcons.star, size: AppConstants.headerButtonIconSize, color: scheme.primary),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Primarna za primanje',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: AppConstants.listRowLineHeight / 15,
                      ),
                    ),
                    Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Semantics(
                label: 'Primarna za primanje',
                child: Switch(
                  value: card.isDefault,
                  // Uključena primarna ostaje crvena (bez `null`), ali dodir ne radi ništa: gasi se uključivanjem druge
                  onChanged: !active || onSelected == null
                      ? null
                      : (value) {
                          if (value && !card.isDefault) {
                            onSelected!();
                          }
                        },
                ),
              ),
            ],
          ),
        ),
      ],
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
    final background = !enabled
        ? scheme.surfaceContainerHigh
        : (destructive ? scheme.primaryContainer : scheme.surfaceContainerLowest);
    final border = enabled && destructive ? context.torvinColors.errorBorder : scheme.outline;
    final radius = BorderRadius.circular(AppConstants.radiusCard);

    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Column(
        spacing: AppConstants.spacingSM,
        children: [
          Container(
            width: AppConstants.quickActionSize,
            height: AppConstants.quickActionSize,
            decoration: BoxDecoration(color: background, borderRadius: radius, border: Border.all(color: border)),
            child: Icon(icon, size: AppConstants.actionTileIconSize, color: iconColor),
          ),
          Text(label, textAlign: TextAlign.center, style: FieldNote.labelStyle(theme)?.copyWith(color: textColor)),
        ],
      ),
    );
  }
}

/// Podaci kartice u dvije kolone. Status je gore uz iznos, pa se ne ponavlja, a ID se ne prikazuje.
class _CardAttributes extends StatelessWidget {
  const _CardAttributes({required this.card, required this.onCopy});

  final CardResponse card;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DetailsPanel(
      children: [
        DetailsRow(
          icon: LucideIcons.hash,
          label: 'Broj kartice',
          value: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(card.maskedNumber, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(width: AppConstants.spacingSM),
              Tooltip(
                message: 'Kopiraj zadnje 4 cifre',
                child: InkResponse(
                  onTap: onCopy,
                  child: Icon(
                    LucideIcons.copy,
                    size: AppConstants.copyIconSize,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (card.name != null) DetailsRow.text(icon: LucideIcons.tag, label: 'Naziv', text: card.name!),
        DetailsRow.text(icon: LucideIcons.creditCard, label: 'Tip', text: card.cardTypeName),
        DetailsRow.text(icon: LucideIcons.coins, label: 'Valuta', text: card.currencyCode),
        DetailsRow.text(icon: LucideIcons.calendar, label: 'Važi do', text: DateFormatter.cardExpiry(card.expiresAt)),
        DetailsRow.text(icon: LucideIcons.user, label: 'Vlasnik', text: card.holderName),
        DetailsRow.text(icon: LucideIcons.calendarPlus, label: 'Dodana', text: DateFormatter.date(card.createdAt)),
      ],
    );
  }
}
