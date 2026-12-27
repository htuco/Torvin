import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filters.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../../../app/widgets/person_header_card.dart';
import '../data/standing_order_providers.dart';
import '../data/standing_orders_repository.dart';

/// Detalji mog trajnog naloga, akcije koje status dozvoljava i historija pokušaja. Prelaze čuva server
/// (`StandingOrderStateMachine`), a ekran ne prikazuje akciju koju nalog u tom statusu nema.
class StandingOrderDetailsScreen extends ConsumerStatefulWidget {
  const StandingOrderDetailsScreen({super.key, required this.orderId});

  final int orderId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao detalji transakcije (1p).
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  ConsumerState<StandingOrderDetailsScreen> createState() => _StandingOrderDetailsScreenState();
}

class _StandingOrderDetailsScreenState extends ConsumerState<StandingOrderDetailsScreen> {
  bool _busy = false;

  /// Filter historije pokušaja; `null` je "Svi".
  StandingOrderExecutionStatus? _status;

  StandingOrdersRepository get _repository => ref.read(standingOrdersRepositoryProvider);

  /// Poslije akcije se osvježe nalog i liste, i kad akcija ne uspije, jer ga je Worker možda u međuvremenu izvršio
  /// ili pauzirao (server tada vraća poruku o promjeni).
  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        showTorvinSnackBar(context, success);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        refreshStandingOrders(ref);
        setState(() => _busy = false);
      }
    }
  }

  /// Otkazan nalog se ne može vratiti (`StandingOrderStateMachine.CancelledIsFinal`), pa ide potvrda (upute §6).
  Future<void> _cancel(StandingOrderResponse order) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.circleX,
      destructive: true,
      title: 'Otkazati nalog za ${_amount(order)}?',
      message:
          'Nalog se više neće izvršavati i ne može se ponovo pokrenuti. Primalac: ${order.recipientName}. '
          'Historija pokušaja ostaje.',
      confirmLabel: 'Otkaži nalog',
    );
    if (confirmed && mounted) {
      await _run(() => _repository.cancel(order.id), 'Nalog za ${_amount(order)} je otkazan.');
    }
  }

  static String _amount(StandingOrderResponse order) =>
      MoneyFormatter.format(order.amount, currency: order.currencyCode);

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(standingOrderProvider(widget.orderId));
    return Scaffold(
      appBar: AppBar(title: const Text('Trajni nalog')),
      body: order.when(
        loading: () => const SkeletonList(blocks: 1, padding: StandingOrderDetailsScreen._padding),
        error: (error, _) => ErrorState.screen(
          title: 'Nalog se nije učitao',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(standingOrderProvider(widget.orderId)),
        ),
        data: _details,
      ),
    );
  }

  Widget _details(StandingOrderResponse order) {
    final note = order.note;
    final end = order.endDate;
    final next = order.nextExecutionAt;
    final cancellationReason = order.cancellationReason;

    return LoadMoreListener(
      onLoadMore: () =>
          ref.read(standingOrderExecutionsProvider((orderId: order.id, status: _status)).notifier).loadMore(),
      child: ListView(
        padding: StandingOrderDetailsScreen._padding.withBottomInset(context),
        children: [
          PersonHeaderCard(
            firstName: order.recipientFirstName,
            lastName: order.recipientLastName,
            photoKey: order.recipientPhotoKey,
            amount: order.amount,
            currency: order.currencyCode,
            statusLabel: order.status.label,
            statusTone: order.status.tone,
          ),
          const SizedBox(height: AppConstants.spacingMD),
          DetailsPanel(
            children: [
              DetailsRow.text(icon: LucideIcons.repeat, label: 'Učestalost', text: order.frequency.label),
              DetailsRow.text(icon: LucideIcons.creditCard, label: 'Sa kartice', text: order.cardLabel),
              DetailsRow.text(
                icon: LucideIcons.calendar,
                label: order.frequency == StandingOrderFrequency.once ? 'Datum' : 'Početak',
                text: DateFormatter.date(order.startDate),
              ),
              if (order.frequency != StandingOrderFrequency.once)
                DetailsRow.text(
                  icon: LucideIcons.calendarX,
                  label: 'Kraj',
                  text: end == null ? 'Bez kraja' : DateFormatter.date(end),
                ),
              if (next != null)
                DetailsRow.text(
                  icon: LucideIcons.calendarClock,
                  label: 'Sljedeće izvršenje',
                  text: DateFormatter.dateTimeComma(next),
                ),
              if (note != null) DetailsRow.text(icon: LucideIcons.messageSquare, label: 'Napomena', text: note),
              if (cancellationReason != null)
                DetailsRow.text(icon: LucideIcons.circleX, label: 'Razlog otkazivanja', text: cancellationReason),
            ],
          ),
          ..._actions(order),
          const SizedBox(height: AppConstants.detailsBlockGap),
          const SectionHeader(title: 'Historija pokušaja'),
          const SizedBox(height: AppConstants.spacingRow),
          _History(
            orderId: order.id,
            status: _status,
            onStatus: (status) => setState(() => _status = status),
          ),
        ],
      ),
    );
  }

  /// Akcije po prelazima iz `StandingOrderStateMachine`: aktivan se pauzira, pauziran nastavlja, oba se mijenjaju i
  /// otkazuju. Otkazan, završen i neuspio nalog nemaju akcija.
  List<Widget> _actions(StandingOrderResponse order) {
    if (!order.status.canEdit) {
      return const [];
    }

    VoidCallback? enabled(VoidCallback onTap) => _busy ? null : onTap;
    final active = order.status == StandingOrderStatus.active;

    return [
      const SizedBox(height: AppConstants.spacingMD),
      if (active)
        OutlinedButton.icon(
          onPressed: enabled(() => _run(() => _repository.pause(order.id), 'Nalog za ${_amount(order)} je pauziran.')),
          icon: const Icon(LucideIcons.pause, size: AppConstants.iconSize),
          label: const Text('Pauziraj'),
        )
      else ...[
        FilledButton.icon(
          onPressed: order.isSourceCardActive
              ? enabled(() => _run(() => _repository.resume(order.id), 'Nalog za ${_amount(order)} je nastavljen.'))
              : null,
          icon: const Icon(LucideIcons.play, size: AppConstants.iconSize),
          label: const Text('Nastavi'),
        ),
        if (!order.isSourceCardActive) ...[
          const SizedBox(height: AppConstants.spacingSM),
          InfoNote(
            'Kartica •••• ${order.sourceCardLast4} nije aktivna. Kroz "Izmijeni" izaberite drugu, ili deblokirajte ovu ako '
            'je blokirana.',
          ),
        ],
      ],
      const SizedBox(height: AppConstants.spacingSM),
      OutlinedButton.icon(
        onPressed: enabled(() => context.push(AppRoutes.editStandingOrder(order.id))),
        icon: const Icon(LucideIcons.pencil, size: AppConstants.iconSize),
        label: const Text('Izmijeni'),
      ),
      const SizedBox(height: AppConstants.spacingSM),
      // Tekstualno dugme 44 ispod, kao "Otkaži zahtjev" (21) i "Otkaži dodavanje" (16c)
      TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: enabled(() => _cancel(order)),
        icon: const Icon(LucideIcons.x, size: AppConstants.iconSize),
        label: const Text('Otkaži nalog'),
      ),
    ];
  }
}

/// Pokušaji izvršenja, najnoviji prvi. Uspješan vodi na transakciju, a neuspješan pokazuje razlog.
class _History extends ConsumerWidget {
  const _History({required this.orderId, required this.status, required this.onStatus});

  final int orderId;
  final StandingOrderExecutionStatus? status;
  final ValueChanged<StandingOrderExecutionStatus?> onStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = standingOrderExecutionsProvider((orderId: orderId, status: status));
    final executions = ref.watch(provider);
    // Prazna historija nema šta filtrirati
    final empty = status == null && (executions.value?.items.isEmpty ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!empty) ...[
          TorvinSegmented<StandingOrderExecutionStatus?>(
            padding: EdgeInsets.zero,
            options: const [
              ('Svi', null),
              ('Uspješni', StandingOrderExecutionStatus.succeeded),
              ('Neuspješni', StandingOrderExecutionStatus.failed),
            ],
            selected: status,
            onSelected: onStatus,
          ),
          const SizedBox(height: AppConstants.spacingRow),
        ],
        _list(context, ref, provider, executions),
      ],
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    AsyncNotifierProvider<StandingOrderExecutions, PagedList<StandingOrderExecutionResponse>> provider,
    AsyncValue<PagedList<StandingOrderExecutionResponse>> executions,
  ) {
    return executions.when(
      loading: () => const SkeletonPanel(),
      error: (error, _) => ErrorState(
        title: 'Historija se nije učitala',
        message: ApiException.messageOf(error),
        onRetry: () => ref.invalidate(provider),
      ),
      data: (page) => page.items.isEmpty
          ? switch (status) {
              null => const EmptyState(
                icon: LucideIcons.history,
                title: 'Nalog još nije izvršavan',
                message: 'Svaki pokušaj plaćanja, uspješan ili ne, pojaviće se ovdje.',
              ),
              final status => EmptyState(
                icon: LucideIcons.searchX,
                title: status == StandingOrderExecutionStatus.succeeded
                    ? 'Nema uspješnih pokušaja'
                    : 'Nema neuspješnih pokušaja',
                message: 'Nijedan pokušaj ovog naloga nema taj ishod.',
                actionLabel: 'Prikaži sve',
                onAction: () => onStatus(null),
                actionStyle: EmptyStateAction.outlined,
              ),
            }
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DetailsPanel.list(
                  children: [
                    for (final execution in page.items)
                      _ExecutionTile(
                        execution: execution,
                        onTap: switch (execution.transactionId) {
                          final id? => () => context.push(AppRoutes.transactionDetails(id)),
                          null => null,
                        },
                      ),
                  ],
                ),
                PagedListFooter(
                  page: page,
                  title: 'Stariji pokušaji se nisu učitali',
                  onRetry: () => ref.read(provider.notifier).loadMore(),
                ),
              ],
            ),
    );
  }
}

/// Red pokušaja: termin i ishod, ispod vrijeme pokušaja s rednim brojem (Worker pokušava isti termin do tri puta) i
/// razlog neuspjeha.
class _ExecutionTile extends StatelessWidget {
  const _ExecutionTile({required this.execution, required this.onTap});

  final StandingOrderExecutionResponse execution;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;
    final secondary = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final reason = execution.failureReason;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Termin ${DateFormatter.date(execution.scheduledFor)}',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: rowHeight),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingRow),
                StatusLabel(label: execution.label, tone: execution.tone),
              ],
            ),
            Text(
              '${DateFormatter.dateTimeComma(execution.createdAt)} · pokušaj ${execution.attemptNumber}',
              style: secondary,
            ),
            if (reason != null) Text(reason, style: secondary?.copyWith(color: scheme.error)),
          ],
        ),
      ),
    );
  }
}
