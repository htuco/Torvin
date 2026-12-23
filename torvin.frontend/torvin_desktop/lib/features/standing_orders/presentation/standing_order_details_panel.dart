import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../../../shared/panel_paged_list.dart';
import '../data/admin_standing_orders_repository.dart';
import '../data/standing_order_providers.dart';

/// Detalji odabranog naloga desno od tabele: uslovi naloga i historija pokušaja izvršenja.
class StandingOrderDetailsPanel extends ConsumerWidget {
  const StandingOrderDetailsPanel({super.key, required this.id, required this.onClose});

  final int id;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(standingOrderDetailProvider(id))) {
      AsyncData(:final value) => PanelCard(
        child: SingleChildScrollView(
          child: _Details(detail: value, onClose: onClose),
        ),
      ),
      AsyncError(:final error) => PanelError(
        error: error,
        onRetry: () => ref.invalidate(standingOrderDetailProvider(id)),
        onClose: onClose,
      ),
      _ => const Align(alignment: Alignment.topCenter, child: SkeletonPanel()),
    };
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.detail, required this.onClose});

  final AdminStandingOrderResponse detail;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final order = detail.order;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          icon: LucideIcons.repeat,
          title: MoneyFormatter.format(order.amount, currency: order.currencyCode),
          status: StatusChip(label: order.status.label, tone: order.status.tone, compact: true),
          onClose: onClose,
        ),
        PanelSection(
          title: 'Trajni nalog',
          items: [
            InfoItem('Vlasnik', detail.owner),
            InfoItem('Primalac', order.recipientName),
            InfoItem('S kartice', order.cardLabel),
            InfoItem('Učestalost', order.frequency.label),
            InfoItem('Početak', DateFormatter.date(order.startDate)),
            InfoItem('Kraj', switch (order.endDate) {
              final end? => DateFormatter.date(end),
              null => 'Bez kraja',
            }),
            if (order.nextExecutionAt case final next?)
              InfoItem('Sljedeće izvršenje', DateFormatter.dateTimeComma(next), wide: true),
            if (order.note case final note?) InfoItem('Napomena', note, wide: true),
          ],
        ),
        PanelContentSection(
          title: 'Pokušaji izvršenja',
          child: PanelPagedList(
            title: 'Pokušaji nisu učitani',
            empty: 'Nalog još nije izvršavan.',
            provider: (page) => standingOrderExecutionsProvider((orderId: order.id, page: page)),
            row: (execution) => _ExecutionRow(execution: execution),
          ),
        ),
      ],
    );
  }
}

/// Jedan pokušaj: termin i ishod, ispod razlog neuspjeha, pa redni broj i vrijeme pokušaja.
class _ExecutionRow extends StatelessWidget {
  const _ExecutionRow({required this.execution});

  final StandingOrderExecutionResponse execution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodySmall;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.colorScheme.surfaceContainerHigh)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Termin ${DateFormatter.date(execution.scheduledFor)}',
                  style: text?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              StatusLabel(label: execution.label, tone: execution.tone, gap: AppConstants.cardStatusDotGap),
            ],
          ),
          if (execution.failureReason case final reason?) Text(reason, style: text),
          Text(
            '${execution.attemptNumber}. pokušaj · ${DateFormatter.dateTimeComma(execution.createdAt)}',
            style: text?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
