import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/admin_cancel_dialog.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../transactions/data/transaction_providers.dart';
import '../data/admin_money_request_response.dart';
import '../data/money_request_providers.dart';

/// Detalji odabranog zahtjeva desno od tabele. Plaćen zahtjev vodi na svoju transakciju, a otvoren se može otkazati.
class MoneyRequestDetailsPanel extends ConsumerWidget {
  const MoneyRequestDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(moneyRequestDetailProvider(id))) {
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(
          child: _Details(request: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(moneyRequestDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.request, required this.onClose});

  final AdminMoneyRequestResponse request;
  final VoidCallback onClose;

  /// Zašto se zahtjev više ne može otkazati (`MoneyRequestStateMachine`), a `null` dok je otvoren.
  String? get _cancelBlockedReason => switch (request.status) {
    MoneyRequestStatus.pending || MoneyRequestStatus.accepted => null,
    MoneyRequestStatus.paid => 'Plaćen zahtjev se ne može otkazati. Povrat ide kroz poništenje transakcije.',
    MoneyRequestStatus.rejected => 'Zahtjev je već odbijen.',
    MoneyRequestStatus.cancelled => 'Zahtjev je već otkazan.',
  };

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final outcome = await showAdminCancelDialog(
      context,
      title: 'Otkazati zahtjev za novac?',
      message:
          '${MoneyFormatter.format(request.amount, currency: request.currencyCode)}. Podnosilac: ${request.requester}. '
          'Platilac: ${request.payer}. Obje strane dobijaju notifikaciju s razlogom.',
      confirmLabel: 'Otkaži zahtjev',
      onCancel: (reason) => ref.read(adminMoneyRequestsRepositoryProvider).cancel(request.id, reason: reason),
    );
    if (outcome == DecisionOutcome.cancelled || !context.mounted) {
      return;
    }
    // I poslije greške, jer je zahtjev možda plaćen u međuvremenu
    ref.invalidate(moneyRequestDetailProvider);
    ref.invalidate(moneyRequestListProvider);
    if (outcome == DecisionOutcome.decided) {
      showTorvinSnackBar(context, 'Zahtjev za novac je otkazan.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          icon: LucideIcons.handCoins,
          title: MoneyFormatter.format(request.amount, currency: request.currencyCode),
          status: StatusChip(label: request.status.label, tone: request.status.tone, compact: true),
          onClose: onClose,
        ),
        PanelSection(
          title: 'Zahtjev za novac',
          items: [
            InfoItem.person('Podnosilac', request.requester, photoKey: request.requesterPhotoKey),
            InfoItem.person('Platilac', request.payer, photoKey: request.payerPhotoKey),
            InfoItem('Podnesen', DateFormatter.dateTimeComma(request.createdAt)),
            if (request.respondedAt case final respondedAt?)
              InfoItem('Odgovoreno', DateFormatter.dateTimeComma(respondedAt)),
            if (request.note case final note?) InfoItem('Napomena', note, wide: true),
            if (request.rejectionReason case final reason?) InfoItem('Razlog odbijanja', reason, wide: true),
            if (request.cancellationReason case final reason?) InfoItem('Razlog otkazivanja', reason, wide: true),
          ],
        ),
        PanelLinks(
          children: [
            if (request.transactionId case final transactionId?)
              OutlinedButton.icon(
                style: PanelLinks.pairStyle,
                onPressed: () {
                  ref.read(selectedTransactionProvider.notifier).select(transactionId);
                  context.push(AppRoutes.transactions);
                },
                icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.detailsActionIconSize),
                label: const Text('Otvori transakciju'),
              ),
            AdminCancelButton(
              label: 'Otkaži zahtjev',
              disabledReason: _cancelBlockedReason,
              onPressed: () => _cancel(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}
