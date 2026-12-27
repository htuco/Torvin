import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_cancel_dialog.dart';
import '../../../shared/decision_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/panel_paged_list.dart';
import '../data/admin_standing_orders_repository.dart';
import '../data/standing_order_providers.dart';

/// Detalji odabranog naloga desno od tabele: uslovi naloga, otkazivanje i historija pokušaja izvršenja.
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

class _Details extends ConsumerWidget {
  const _Details({required this.detail, required this.onClose});

  final AdminStandingOrderResponse detail;
  final VoidCallback onClose;

  /// Zašto se nalog više ne može otkazati (`StandingOrderStateMachine`), a `null` dok može biti izvršen.
  String? get _cancelBlockedReason => switch (detail.order.status) {
    StandingOrderStatus.active || StandingOrderStatus.paused => null,
    StandingOrderStatus.cancelled => 'Nalog je već otkazan.',
    StandingOrderStatus.completed => 'Završen nalog se ne može otkazati.',
    StandingOrderStatus.failed => 'Nalog je već zaustavljen poslije neuspjelih pokušaja.',
  };

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final order = detail.order;
    final outcome = await showAdminCancelDialog(
      context,
      title: 'Otkazati trajni nalog?',
      message:
          '${MoneyFormatter.format(order.amount, currency: order.currencyCode)}. Vlasnik: ${detail.owner}. '
          'Primalac: ${order.recipientName}. Nalog se više ne izvršava, a vlasnik dobija notifikaciju s razlogom.',
      confirmLabel: 'Otkaži nalog',
      onCancel: (reason) => ref.read(adminStandingOrdersRepositoryProvider).cancel(order.id, reason: reason),
    );
    if (outcome == DecisionOutcome.cancelled || !context.mounted) {
      return;
    }
    // I poslije greške, jer je Worker možda izvršio termin u međuvremenu
    ref.invalidate(standingOrderDetailProvider);
    ref.invalidate(standingOrderListProvider);
    ref.invalidate(standingOrderExecutionsProvider);
    if (outcome == DecisionOutcome.decided) {
      showTorvinSnackBar(context, 'Trajni nalog je otkazan.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            InfoItem.person('Vlasnik', detail.owner, photoKey: detail.ownerPhotoKey),
            InfoItem.person('Primalac', order.recipientName, photoKey: order.recipientPhotoKey),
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
            if (order.cancellationReason case final reason?) InfoItem('Razlog otkazivanja', reason, wide: true),
          ],
        ),
        PanelLinks(
          children: [
            AdminCancelButton(
              label: 'Otkaži nalog',
              disabledReason: _cancelBlockedReason,
              onPressed: () => _cancel(context, ref),
            ),
          ],
        ),
        PanelContentSection(
          title: 'Pokušaji izvršenja',
          child: _Executions(orderId: order.id),
        ),
      ],
    );
  }
}

/// Pokušaji naloga s filterom ishoda.
class _Executions extends StatefulWidget {
  const _Executions({required this.orderId});

  final int orderId;

  @override
  State<_Executions> createState() => _ExecutionsState();
}

class _ExecutionsState extends State<_Executions> {
  /// `null` su svi pokušaji.
  StandingOrderExecutionStatus? _status;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedToggle<StandingOrderExecutionStatus?>(
          values: const [null, ...StandingOrderExecutionStatus.values],
          label: (status) => switch (status) {
            null => 'Svi',
            StandingOrderExecutionStatus.succeeded => 'Uspješni',
            StandingOrderExecutionStatus.failed => 'Neuspješni',
          },
          selected: _status,
          onSelected: (status) => setState(() => _status = status),
        ),
        const SizedBox(height: AppConstants.spacingSM),
        SizedBox(
          width: double.infinity,
          child: PanelPagedList(
            // Novi filter kreće od prve stranice
            key: ValueKey(_status),
            title: 'Pokušaji nisu učitani',
            empty: switch (_status) {
              null => 'Nalog još nije izvršavan.',
              StandingOrderExecutionStatus.succeeded => 'Nalog nema uspješnih pokušaja.',
              StandingOrderExecutionStatus.failed => 'Nalog nema neuspješnih pokušaja.',
            },
            provider: (page) =>
                standingOrderExecutionsProvider((orderId: widget.orderId, page: page, status: _status)),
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
