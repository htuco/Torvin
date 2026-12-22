import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/details_panel.dart';
import '../../transactions/data/transaction_providers.dart';
import '../data/admin_money_request_response.dart';
import '../data/money_request_providers.dart';

/// Detalji odabranog zahtjeva desno od tabele. Plaćen zahtjev vodi na svoju transakciju.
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
            InfoItem('Podnosilac', request.requester),
            InfoItem('Platilac', request.payer),
            InfoItem('Podnesen', DateFormatter.dateTimeComma(request.createdAt)),
            if (request.respondedAt case final respondedAt?)
              InfoItem('Odgovoreno', DateFormatter.dateTimeComma(respondedAt)),
            if (request.note case final note?) InfoItem('Napomena', note, wide: true),
            if (request.rejectionReason case final reason?) InfoItem('Razlog odbijanja', reason, wide: true),
          ],
        ),
        if (request.transactionId case final transactionId?)
          PanelLinks(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  ref.read(selectedTransactionProvider.notifier).select(transactionId);
                  context.go(AppRoutes.transactions);
                },
                icon: const Icon(LucideIcons.arrowLeftRight, size: AppConstants.detailsActionIconSize),
                label: const Text('Otvori transakciju'),
              ),
            ],
          ),
      ],
    );
  }
}
