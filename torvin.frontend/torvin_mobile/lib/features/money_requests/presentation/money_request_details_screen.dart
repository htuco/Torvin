import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/initials_avatar.dart';
import '../../cards/data/card_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../data/money_request_providers.dart';
import '../data/money_request_response.dart';
import '../data/money_requests_repository.dart';
import 'money_request_status.dart';
import 'pay_request_dialog.dart';
import 'reject_request_dialog.dart';

/// Detalji jednog mog zahtjeva za novac i akcije koje moja strana smije u tom statusu. Prelaze čuva server
/// (`MoneyRequestStateMachine`), a ekran ne prikazuje akciju koju moja strana u tom statusu ne može uraditi.
class MoneyRequestDetailsScreen extends ConsumerStatefulWidget {
  const MoneyRequestDetailsScreen({super.key, required this.requestId});

  final int requestId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao detalji transakcije (1p).
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  ConsumerState<MoneyRequestDetailsScreen> createState() => _MoneyRequestDetailsScreenState();
}

class _MoneyRequestDetailsScreenState extends ConsumerState<MoneyRequestDetailsScreen> {
  bool _busy = false;

  MoneyRequestsRepository get _repository => ref.read(moneyRequestsRepositoryProvider);

  /// Poslije akcije se osvježe zahtjev i liste, i kad akcija ne uspije, jer je druga strana možda u međuvremenu
  /// promijenila zahtjev (server tada vraća poruku o promjeni).
  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        showTorvinSnackBar(context, success);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message);
      }
    } finally {
      if (mounted) {
        refreshMoneyRequests(ref);
        setState(() => _busy = false);
      }
    }
  }

  /// Prihvatanje ne pomjera novac, ali je nepovratno za platioca: prihvaćen zahtjev se više ne može odbiti
  /// (`MoneyRequestStateMachine.AcceptedCannotBeRejected`), pa ide potvrda (upute §6).
  Future<void> _accept(MoneyRequestResponse request) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.check,
      title: 'Prihvatiti zahtjev za ${_amount(request)}?',
      message: 'Prihvaćen zahtjev se više ne može odbiti, samo platiti. Podnosilac: ${request.counterpartyName}.',
      confirmLabel: 'Prihvati',
    );
    if (confirmed && mounted) {
      await _run(() => _repository.accept(request.id), 'Zahtjev je prihvaćen.');
    }
  }

  /// Dijalog sam šalje odbijanje i ostaje otvoren dok server ne prihvati, da greška stoji ispod polja razloga.
  /// Zahtjev se osvježi i kad korisnik odustane poslije greške, jer ga je druga strana možda promijenila.
  Future<void> _reject(MoneyRequestResponse request) async {
    final rejected = await showRejectRequestDialog(
      context,
      amount: _amount(request),
      requester: request.counterpartyName,
      onReject: (reason) => _repository.reject(request.id, reason: reason),
    );
    if (!mounted) {
      return;
    }
    refreshMoneyRequests(ref);
    if (rejected) {
      showTorvinSnackBar(context, 'Zahtjev je odbijen.');
    }
  }

  Future<void> _pay(MoneyRequestResponse request, List<CardResponse> cards) async {
    final cardId = await showPayRequestDialog(
      context,
      amount: _amount(request),
      requester: request.counterpartyName,
      cards: cards,
      onPay: (cardId) => _repository.pay(request.id, fromCardId: cardId),
    );
    if (!mounted) {
      return;
    }
    refreshMoneyRequests(ref);
    if (cardId != null) {
      // Balans kartice, njena historija, moja historija i Početna su se promijenili
      refreshTransactions(ref, cardId: cardId);
      showTorvinSnackBar(context, 'Plaćeno ${_amount(request)}.');
    }
  }

  Future<void> _cancel(MoneyRequestResponse request) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.circleX,
      destructive: true,
      title: 'Otkazati zahtjev za ${_amount(request)}?',
      message: 'Platilac više neće moći platiti ovaj zahtjev. Novi zahtjev možete poslati kad god želite.',
      confirmLabel: 'Otkaži zahtjev',
    );
    if (confirmed && mounted) {
      await _run(() => _repository.cancel(request.id), 'Zahtjev je otkazan.');
    }
  }

  static String _amount(MoneyRequestResponse request) =>
      MoneyFormatter.format(request.amount, currency: request.currencyCode);

  @override
  Widget build(BuildContext context) {
    final request = ref.watch(moneyRequestProvider(widget.requestId));
    return Scaffold(
      appBar: AppBar(title: const Text('Zahtjev za novac')),
      body: request.when(
        loading: () => const SkeletonList(blocks: 1, padding: MoneyRequestDetailsScreen._padding),
        error: (error, _) => ErrorState.screen(
          title: 'Zahtjev se nije učitao',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(moneyRequestProvider(widget.requestId)),
        ),
        data: _details,
      ),
    );
  }

  Widget _details(MoneyRequestResponse request) {
    final note = request.note;
    final reason = request.rejectionReason;
    final respondedAt = request.respondedAt;

    return ListView(
      padding: MoneyRequestDetailsScreen._padding,
      children: [
        _Header(request: request),
        const SizedBox(height: AppConstants.spacingMD),
        DetailsPanel(
          children: [
            DetailsRow.text(
              icon: LucideIcons.calendarClock,
              label: 'Datum i vrijeme',
              text: DateFormatter.dateTimeComma(request.createdAt),
            ),
            DetailsRow.text(
              icon: request.isReceived ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
              label: 'Zahtjev',
              text: request.isReceived ? 'Primljen' : 'Poslan',
            ),
            DetailsRow.text(
              icon: LucideIcons.user,
              label: request.isReceived ? 'Podnosilac' : 'Platilac',
              text: request.counterpartyName,
            ),
            if (note != null) DetailsRow.text(icon: LucideIcons.messageSquare, label: 'Poruka', text: note),
            if (respondedAt != null)
              DetailsRow.text(
                icon: LucideIcons.clock,
                label: 'Odgovoreno',
                text: DateFormatter.dateTimeComma(respondedAt),
              ),
            if (reason != null) DetailsRow.text(icon: LucideIcons.circleX, label: 'Razlog odbijanja', text: reason),
          ],
        ),
        ..._actions(request),
      ],
    );
  }

  /// Akcije po tabeli iz plana 21, iste kao prelazi u `MoneyRequestStateMachine`.
  List<Widget> _actions(MoneyRequestResponse request) {
    const gap = SizedBox(height: AppConstants.spacingMD);
    VoidCallback? enabled(VoidCallback onTap) => _busy ? null : onTap;
    final transactionId = request.transactionId;

    return switch ((request.isReceived, request.status)) {
      (true, MoneyRequestStatus.pending) => [
        gap,
        FilledButton.icon(
          onPressed: enabled(() => _accept(request)),
          icon: const Icon(LucideIcons.check, size: AppConstants.iconSize),
          label: const Text('Prihvati'),
        ),
        const SizedBox(height: AppConstants.spacingSM),
        OutlinedButton.icon(
          onPressed: enabled(() => _reject(request)),
          icon: const Icon(LucideIcons.x, size: AppConstants.iconSize),
          label: const Text('Odbij'),
        ),
      ],
      (true, MoneyRequestStatus.accepted) => [gap, _PayButton(request: request, busy: _busy, onPay: _pay)],
      (false, MoneyRequestStatus.pending || MoneyRequestStatus.accepted) => [
        const SizedBox(height: AppConstants.spacingSM),
        // Tekstualno dugme 44 ispod panela, kao "Otkaži dodavanje" kartice (16c)
        TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: enabled(() => _cancel(request)),
          icon: const Icon(LucideIcons.x, size: AppConstants.iconSize),
          label: const Text('Otkaži zahtjev'),
        ),
      ],
      (_, MoneyRequestStatus.paid) when transactionId != null => [
        gap,
        OutlinedButton.icon(
          onPressed: () => context.push(AppRoutes.transactionDetails(transactionId)),
          icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.iconSize),
          label: const Text('Detalji transakcije'),
        ),
      ],
      _ => const [],
    };
  }
}

/// "Plati" s mojim aktivnim karticama u valuti zahtjeva. Bez takve kartice dugme je onemogućeno uz razlog (upute
/// §6), a dok se kartice učitavaju samo onemogućeno.
class _PayButton extends ConsumerWidget {
  const _PayButton({required this.request, required this.busy, required this.onPay});

  final MoneyRequestResponse request;
  final bool busy;
  final void Function(MoneyRequestResponse request, List<CardResponse> cards) onPay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeCards = ref.watch(activeCardsProvider);
    final cards = activeCards.value?.where((card) => card.currencyCode == request.currencyCode).toList();
    final noCard = cards != null && cards.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: busy || cards == null || cards.isEmpty ? null : () => onPay(request, cards),
          icon: const Icon(LucideIcons.handCoins, size: AppConstants.iconSize),
          label: const Text('Plati'),
        ),
        if (noCard) ...[
          const SizedBox(height: AppConstants.spacingSM),
          InfoNote('Plaćanje traži aktivnu karticu u valuti ${request.currencyCode}.'),
        ],
        if (activeCards.hasError) ...[
          const SizedBox(height: AppConstants.spacingSM),
          InfoNote('Kartice za plaćanje se nisu učitale. ${ApiException.messageOf(activeCards.error!)}'),
        ],
      ],
    );
  }
}

/// Zaglavna kartica kao u detaljima transakcije (1p): avatar druge strane, ime, iznos i status. Iznos je bez
/// predznaka, jer zahtjev ne pomjera novac dok nije plaćen.
class _Header extends StatelessWidget {
  const _Header({required this.request});

  final MoneyRequestResponse request;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const gap = SizedBox(height: AppConstants.spacingSM);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingLG, horizontal: AppConstants.spacingMD),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      child: Column(
        children: [
          InitialsAvatar(
            firstName: request.counterpartyFirstName,
            lastName: request.counterpartyLastName,
            size: AppConstants.transactionAvatarSize,
            initialsSize: AppConstants.transactionInitialsSize,
          ),
          gap,
          Text(
            request.counterpartyName,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
          gap,
          MoneyText(
            request.amount,
            currency: request.currencyCode,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: AppConstants.transactionAmountSize,
              height: AppConstants.transactionAmountLineHeight / AppConstants.transactionAmountSize,
            ),
          ),
          gap,
          StatusChip(label: request.status.label, tone: request.status.tone),
        ],
      ),
    );
  }
}
