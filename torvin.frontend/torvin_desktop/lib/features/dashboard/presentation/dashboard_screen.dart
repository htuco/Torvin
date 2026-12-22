import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/details_panel.dart';
import '../../cards/data/card_providers.dart';
import '../../users/data/user_providers.dart';
import '../../users/data/user_response.dart';
import '../data/admin_dashboard_response.dart';
import '../data/dashboard_providers.dart';
import 'dashboard_format.dart';
import 'kpi_card.dart';
import 'pending_queue_card.dart';
import 'recent_transactions_card.dart';
import 'volume_chart.dart';

/// Dashboard admina (2a): KPI kartice, grafikon volumena za izabrani period, "Čeka na obradu" i posljednje
/// transakcije. Bez ijedne transakcije u sistemu je prazno stanje (2b), a greška pokriva ekran ispod zaglavlja.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  /// Redova u "Posljednje transakcije" (2a). Server vraća više, a dashboard prikazuje koliko ima dizajn.
  static const int recentTransactionRows = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final range = ref.watch(dashboardRangeProvider);
    final dashboard = ref.watch(dashboardProvider);
    final value = dashboard.value;
    final empty = value != null && value.data.transactionCount == 0;
    final subtitle = [
      DashboardFormat.weekdayDate(DateTime.now()),
      if (value != null && !empty) 'podaci osvježeni u ${DateFormatter.time(value.loadedAt)}',
    ].join(' · ');

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dashboard', style: theme.textTheme.headlineMedium),
              Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        // Bez prometa period nema šta da pokaže (2b)
        if (!empty) _RangeToggle(selected: range, onSelected: ref.read(dashboardRangeProvider.notifier).select),
      ],
    );

    return Padding(
      padding: AppConstants.adminContentPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          // Prazno stanje 2b ima 20 do KPI kartica, a 2a 16
          SizedBox(height: empty ? AppConstants.adminSectionGap : AppConstants.dashboardGap),
          Expanded(
            child: switch (dashboard) {
              AsyncError(:final error) when !dashboard.isLoading => ErrorState.screen(
                title: 'Dashboard nije učitan',
                message: ApiException.messageOf(error),
                onRetry: () => ref.invalidate(dashboardProvider),
              ),
              // Promjena perioda ostavlja stare brojke dok novi ne stignu, a prvo učitavanje je skeleton
              _ when value == null => const Align(alignment: Alignment.topCenter, child: SkeletonList()),
              _ when empty => _EmptyDashboard(data: value.data),
              _ => SingleChildScrollView(
                child: _Content(range: range, data: value.data),
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.range, required this.data});

  final AdminDashboardRange range;
  final AdminDashboardResponse data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KpiRow(range: range, data: data),
        const SizedBox(height: AppConstants.dashboardGap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: VolumeChart(range: range, data: data),
              ),
              const SizedBox(width: AppConstants.dashboardGap),
              SizedBox(
                width: AppConstants.pendingQueueWidth,
                child: PendingQueueCard(
                  items: [
                    PendingQueueItem(
                      label: 'Zahtjevi za poništenje',
                      icon: LucideIcons.rotateCcw,
                      state: 'Na čekanju',
                      tone: StatusTone.warning,
                      count: data.pendingReversalCount,
                      onTap: () => context.go(AppRoutes.reversals),
                    ),
                    PendingQueueItem(
                      label: 'Neverifikovani korisnici',
                      icon: LucideIcons.userCheck,
                      state: 'Čeka verifikaciju',
                      tone: StatusTone.warning,
                      count: data.unverifiedUserCount,
                      onTap: () {
                        ref.read(userFilterProvider.notifier).show(UserStatus.unverified);
                        context.go(AppRoutes.users);
                      },
                    ),
                    PendingQueueItem(
                      label: 'Prijavljene kartice',
                      icon: LucideIcons.triangleAlert,
                      state: 'Izgubljene ili ukradene',
                      tone: StatusTone.error,
                      count: data.reportedCardCount,
                      onTap: () {
                        ref.read(cardFilterProvider.notifier).showReported();
                        context.go(AppRoutes.cards);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.dashboardGap),
        RecentTransactionsCard(
          transactions: data.recentTransactions.take(DashboardScreen.recentTransactionRows).toList(),
          onShowAll: () => context.go(AppRoutes.transactions),
        ),
      ],
    );
  }
}

/// Pet KPI kartica u redu (2a).
class _KpiRow extends StatelessWidget {
  const _KpiRow({required this.range, required this.data, this.empty = false});

  final AdminDashboardRange range;
  final AdminDashboardResponse data;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final todayChange = DashboardFormat.change(
      data.transactionsToday.toDouble(),
      data.transactionsYesterday.toDouble(),
    );
    final turnoverChange = DashboardFormat.change(data.turnover, data.previousTurnover);
    final firstTransaction = data.firstTransactionAt;
    final others = data.otherCurrencyTurnover
        .map((turnover) => MoneyFormatter.format(turnover.total, currency: turnover.currencyCode))
        .join(' · ');

    final cards = [
      KpiCard(
        label: 'Korisnici',
        icon: LucideIcons.users,
        value: CountFormatter.format(data.userCount),
        note: '+${CountFormatter.format(data.newUsersThisMonth)} ovaj mjesec',
        noteTone: data.newUsersThisMonth > 0 ? KpiNoteTone.positive : KpiNoteTone.neutral,
        empty: empty,
      ),
      KpiCard(
        label: 'Aktivne kartice',
        icon: LucideIcons.creditCard,
        value: CountFormatter.format(data.activeCardCount),
        note: '${CountFormatter.format(data.blockedCardCount)} blokiranih',
        empty: empty,
      ),
      KpiCard(
        label: 'Transakcije danas',
        icon: LucideIcons.activity,
        value: CountFormatter.format(data.transactionsToday),
        note: todayChange == null
            ? 'Jučer: ${CountFormatter.format(data.transactionsYesterday)}'
            : '$todayChange u odnosu na jučer',
        noteTone: _tone(data.transactionsToday.toDouble(), data.transactionsYesterday.toDouble(), todayChange),
        empty: empty,
      ),
      KpiCard(
        label: 'Transakcije ukupno',
        icon: LucideIcons.arrowLeftRight,
        value: CountFormatter.format(data.transactionCount),
        note: firstTransaction == null ? null : 'od ${DateFormatter.date(firstTransaction)}',
        empty: empty,
      ),
      KpiCard(
        label: 'Promet · ${range.label.toLowerCase()}',
        icon: LucideIcons.banknote,
        // Bez prometa je cijeli iznos jedne veličine ("0,00 BAM", 2b), a inače je valuta manja
        value: empty ? MoneyFormatter.format(0, currency: data.turnoverCurrencyCode) : DashboardFormat.turnover(data.turnover),
        unit: empty ? null : data.turnoverCurrencyCode,
        note: turnoverChange == null ? null : '$turnoverChange u odnosu na ${range.previousPeriod}',
        noteTone: _tone(data.turnover, data.previousTurnover, turnoverChange),
        empty: empty,
      ),
    ];

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (index, card) in cards.indexed) ...[
              if (index > 0) const SizedBox(width: AppConstants.dashboardGap),
              Expanded(child: card),
            ],
          ],
        ),
        // Kursa nema, pa promet ostalih valuta nije u zbiru nego napomena ispod kartica
        if (others.isNotEmpty) ...[
          const SizedBox(height: AppConstants.spacingSM),
          Text(
            'Promet u ostalim valutama (${range.label.toLowerCase()}): $others',
            textAlign: TextAlign.end,
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  static KpiNoteTone _tone(double current, double previous, String? change) => switch (change) {
    null => KpiNoteTone.neutral,
    _ when current > previous => KpiNoteTone.positive,
    _ when current < previous => KpiNoteTone.negative,
    _ => KpiNoteTone.neutral,
  };
}

/// Sistem bez ijedne transakcije (2b): sive KPI kartice i kartica "Još nema prometa".
class _EmptyDashboard extends StatelessWidget {
  const _EmptyDashboard({required this.data});

  final AdminDashboardResponse data;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KpiRow(range: AdminDashboardRange.last30Days, data: data, empty: true),
        const SizedBox(height: AppConstants.adminSectionGap),
        Expanded(
          child: PanelCard(
            child: EmptyState.screen(
              icon: LucideIcons.chartColumn,
              title: 'Još nema prometa',
              message: 'Grafikon i lista transakcija popuniće se čim prvi korisnici otvore kartice i pošalju novac.',
              actionLabel: 'Otvori Korisnike',
              actionStyle: EmptyStateAction.adminPrimary,
              messageWidth: AppConstants.adminStateMessageWidth,
              actionIcon: LucideIcons.users,
              onAction: () => context.go(AppRoutes.users),
              bottomInset: 0,
            ),
          ),
        ),
      ],
    );
  }
}

/// Prekidač perioda (2a): okvir s ivicom, izabran segment taman s 600, ostali sekundarni s 500.
class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.selected, required this.onSelected});

  final AdminDashboardRange selected;
  final ValueChanged<AdminDashboardRange> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppConstants.rangeToggleInset),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border.all(color: scheme.outline),
        borderRadius: BorderRadius.circular(AppConstants.radiusControl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, range) in AdminDashboardRange.values.indexed) ...[
            if (index > 0) const SizedBox(width: AppConstants.rangeToggleGap),
            Material(
              color: range == selected ? scheme.inverseSurface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppConstants.rangeSegmentRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppConstants.rangeSegmentRadius),
                onTap: range == selected ? null : () => onSelected(range),
                child: Container(
                  height: AppConstants.rangeSegmentHeight,
                  padding: const EdgeInsets.symmetric(horizontal: AppConstants.rangeSegmentPadding),
                  alignment: Alignment.center,
                  child: Text(
                    range.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: range == selected ? FontWeight.w600 : FontWeight.w500,
                      color: range == selected ? scheme.onInverseSurface : context.torvinColors.neutralChip,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
