import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../data/reversal_detail_response.dart';
import '../data/reversal_providers.dart';
import 'reversal_decision_dialogs.dart';

/// Detalji odabranog zahtjeva desno od tabele (po uzoru na panel korisnika u 2d): zahtjev i razlog podnosioca,
/// originalna transakcija s obje strane i odluka. O zahtjevu na čekanju se ovdje odlučuje.
class ReversalDetailsPanel extends ConsumerWidget {
  const ReversalDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(reversalDetailProvider(id));

    return switch (detail) {
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(
          child: _Details(detail: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(reversalDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.detail, required this.onClose});

  final ReversalRequestDetailResponse detail;
  final VoidCallback onClose;

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(reversalDetailProvider(detail.request.id).notifier);
    final outcome = await showApproveReversalDialog(context, detail: detail, onApprove: notifier.approve);
    if (context.mounted) {
      _finish(context, notifier, outcome, 'Poništenje $_amount je odobreno. Podnosilac: $_requester.');
    }
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(reversalDetailProvider(detail.request.id).notifier);
    final outcome = await showRejectReversalDialog(context, detail: detail, onReject: notifier.reject);
    if (context.mounted) {
      _finish(context, notifier, outcome, 'Zahtjev za $_amount je odbijen. Podnosilac: $_requester.');
    }
  }

  String get _amount => MoneyFormatter.format(detail.request.amount, currency: detail.request.currencyCode);

  String get _requester => '${detail.request.requestedByFirstName} ${detail.request.requestedByLastName}';

  void _finish(BuildContext context, ReversalDetail notifier, DecisionOutcome outcome, String success) {
    switch (outcome) {
      case DecisionOutcome.decided:
        showTorvinSnackBar(context, success);
      case DecisionOutcome.failed:
        notifier.reload();
      case DecisionOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final request = detail.request;
    final transaction = detail.originalTransaction;
    final pending = request.status == ReversalRequestStatus.pending;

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
                  Container(
                    width: AppConstants.detailsPanelIconSize,
                    height: AppConstants.detailsPanelIconSize,
                    decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                    child: Icon(LucideIcons.rotateCcw, size: AppConstants.iconSize, color: scheme.primary),
                  ),
                  const SizedBox(width: AppConstants.detailsPanelIconGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Zahtjev za poništenje', style: theme.textTheme.titleLarge),
                        const SizedBox(height: AppConstants.spacingXS),
                        StatusChip(label: request.status.label, tone: request.status.tone, compact: true),
                      ],
                    ),
                  ),
                  PanelCloseButton(onPressed: onClose),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              InfoGrid(
                items: [
                  InfoItem.person(
                    'Podnosilac',
                    '${request.requestedByFirstName} ${request.requestedByLastName}',
                    photoKey: request.requestedByPhotoKey,
                  ),
                  InfoItem('Podnesen', DateFormatter.dateTimeComma(request.createdAt)),
                  InfoItem(
                    'Iznos',
                    MoneyFormatter.format(request.amount, currency: request.currencyCode),
                    strong: true,
                  ),
                  InfoItem('Referenca', request.transactionReferenceNumber),
                  InfoItem('Razlog korisnika', request.reason, wide: true),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMD),
              // Odlučen ili otkazan zahtjev ima onemogućene akcije s objašnjenjem (upute §6)
              _ActionsNote(
                message: switch (request.status) {
                  ReversalRequestStatus.pending => null,
                  ReversalRequestStatus.cancelled => 'Podnosilac je otkazao zahtjev.',
                  _ => 'O zahtjevu je već odlučeno.',
                },
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: pending ? () => _approve(context, ref) : null,
                        icon: const Icon(LucideIcons.check, size: AppConstants.detailsActionIconSize),
                        label: const Text('Odobri'),
                      ),
                    ),
                    const SizedBox(width: AppConstants.spacingSM),
                    Expanded(
                      child: OutlinedButton.icon(
                        // Obrub i tekst u boji greške ("Blokiraj" u 2d), bez providnog sloja kao sva dugmad teme
                        style: OutlinedButton.styleFrom(foregroundColor: scheme.error, overlayColor: Colors.transparent)
                            .copyWith(
                              side: WidgetStateProperty.resolveWith(
                                (states) => BorderSide(
                                  color: states.contains(WidgetState.disabled) ? scheme.outline : scheme.error,
                                ),
                              ),
                            ),
                        onPressed: pending ? () => _reject(context, ref) : null,
                        icon: const Icon(LucideIcons.x, size: AppConstants.detailsActionIconSize),
                        label: const Text('Odbij'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        PanelSection(
          title: 'Originalna transakcija',
          items: [
            InfoItem.person(
              'Pošiljalac',
              transaction.sender,
              person: '${transaction.senderFirstName} ${transaction.senderLastName}',
              photoKey: transaction.senderPhotoKey,
              wide: true,
            ),
            InfoItem.person(
              'Primalac',
              transaction.receiver,
              person: '${transaction.receiverFirstName} ${transaction.receiverLastName}',
              photoKey: transaction.receiverPhotoKey,
              wide: true,
            ),
            InfoItem('Vrsta', transaction.transactionTypeName),
            InfoItem('Status', transaction.transactionStatusName),
            InfoItem('Datum', DateFormatter.dateTimeComma(transaction.createdAt)),
            InfoItem('Iznos', MoneyFormatter.format(transaction.amount, currency: transaction.currencyCode)),
            if (transaction.note case final note?) InfoItem('Napomena', note, wide: true),
          ],
        ),
        if (!pending) _DecisionSection(detail: detail),
      ],
    );
  }
}

/// Objašnjenje onemogućenih akcija u tooltipu; bez njega akcije su dostupne.
class _ActionsNote extends StatelessWidget {
  const _ActionsNote({required this.message, required this.child});

  final String? message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return message == null ? child : Tooltip(message: message, child: child);
  }
}

/// Odluka administratora ili otkazivanje podnosioca, ispod originalne transakcije.
class _DecisionSection extends StatelessWidget {
  const _DecisionSection({required this.detail});

  final ReversalRequestDetailResponse detail;

  @override
  Widget build(BuildContext context) {
    final request = detail.request;
    final decidedAt = request.decidedAt;

    return PanelSection(
      // Uvijek slijedi sekciju originalne transakcije
      first: false,
      title: request.status == ReversalRequestStatus.cancelled ? 'Otkazivanje' : 'Odluka',
      items: [
        if (detail.decidedBy case final decidedBy?)
          InfoItem.person(
            'Odlučio',
            decidedBy,
            photoKey: detail.decidedByPhotoKey,
            starred: detail.isDeciderSystemAdmin,
          )
        else
          const InfoItem('Otkazao', 'Podnosilac'),
        if (decidedAt != null) InfoItem('Datum', DateFormatter.dateTimeComma(decidedAt)),
        if (detail.correctiveTransactionReferenceNumber case final reference?)
          InfoItem('Korektivna transakcija', reference, wide: true),
        if (request.decisionReason case final reason?) InfoItem('Obrazloženje', reason, wide: true),
      ],
    );
  }
}
