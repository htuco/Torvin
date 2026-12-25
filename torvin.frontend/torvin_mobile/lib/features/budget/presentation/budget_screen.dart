import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/filters.dart';
import '../../../app/widgets/header_add_button.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../data/budget_providers.dart';
import '../data/budget_response.dart';
import 'budget_text.dart';
import 'budget_tile.dart';

/// Moji budžeti po mjesecima: tekući mjesec, a strelicama prethodni i sljedeći (parametar pretrage liste). Novi
/// budžet ide u mjesec koji je izabran.
class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({super.key});

  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  BudgetMonth _month = (year: DateTime.now().year, month: DateTime.now().month);

  /// Dan 1 pomjeren za mjesec; `DateTime` sam prelazi u drugu godinu.
  void _shift(int months) {
    final date = DateTime(_month.year, _month.month + months);
    setState(() => _month = (year: date.year, month: date.month));
  }

  void _newBudget() => context.push(AppRoutes.newBudget(_month.year, _month.month));

  @override
  Widget build(BuildContext context) {
    final month = _month;
    final budgets = ref.watch(budgetListProvider(month));

    return Scaffold(
      appBar: AppBar(
        // Sjena crvenog "+" izlazi ispod zaglavlja
        clipBehavior: Clip.none,
        title: const Text('Budžet'),
        actions: [
          HeaderAddButton(tooltip: 'Novi budžet', onPressed: _newBudget),
        ],
      ),
      // Prevlačenje lijevo i desno mijenja mjesec, kao strelice
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity != 0) {
            _shift(velocity < 0 ? 1 : -1);
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppConstants.cardDetailsTop),
            _MonthSwitcher(month: month, onShift: _shift),
            const SizedBox(height: AppConstants.spacingMD),
            Expanded(
              child: budgets.when(
                loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
                error: (error, _) => _state(
                  ErrorState.screen(
                    title: 'Budžeti se nisu učitali',
                    message: ApiException.messageOf(error),
                    onRetry: () => ref.invalidate(budgetListProvider(month)),
                  ),
                ),
                data: (page) => page.items.isEmpty
                    ? _state(
                        EmptyState.screen(
                          icon: LucideIcons.chartPie,
                          title: 'Nema budžeta u ovom mjesecu',
                          message: 'Postavite mjesečni limit za kategoriju, pa pratite koliko ste potrošili.',
                          actionLabel: 'Novi budžet',
                          onAction: _newBudget,
                          actionStyle: EmptyStateAction.compact,
                        ),
                      )
                    : _list(page),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Stanje preko ekrana stoji iznad dna sadržaja (16), kao lista ciljeva štednje.
  static Widget _state(Widget state) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingMD),
    child: state,
  );

  Widget _list(PagedList<BudgetResponse> page) {
    return LoadMoreListener(
      onLoadMore: () => ref.read(budgetListProvider(_month).notifier).loadMore(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingLG,
          0,
          AppConstants.spacingLG,
          AppConstants.spacingMD,
        ).withBottomInset(context),
        children: [
          // Pregled se računa samo kad su svi budžeti mjeseca učitani
          if (page.items.length == page.totalCount)
            for (final currency in {for (final budget in page.items) budget.currencyCode}) ...[
              _Overview(
                month: _month,
                budgets: page.items.where((budget) => budget.currencyCode == currency).toList(),
              ),
              const SizedBox(height: AppConstants.spacingLG),
            ],
          Row(
            children: [
              Expanded(child: Text('Kategorije', style: Theme.of(context).textTheme.titleLarge)),
              Text(
                countText(page.totalCount, 'budžet', 'budžeta', 'budžeta'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingRow),
          for (final budget in page.items) ...[
            BudgetTile(budget: budget, onTap: () => context.push(AppRoutes.editBudget(budget.id))),
            const SizedBox(height: AppConstants.spacingRow),
          ],
          PagedListFooter(
            page: page,
            title: 'Ostali budžeti se nisu učitali',
            onRetry: () => ref.read(budgetListProvider(_month).notifier).loadMore(),
          ),
          const _Legend(),
        ],
      ),
    );
  }
}

/// Izbor mjeseca (v3 §10): siva traka 48 s bijelim strelicama 40 i mjesecom u sredini.
class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({required this.month, required this.onShift});

  final BudgetMonth month;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = IconButton.styleFrom(
      fixedSize: const Size.square(AppConstants.closeButtonSize),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.segmentRadius)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
      child: Container(
        padding: const EdgeInsets.all(AppConstants.segmentInset),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppConstants.radiusControl),
        ),
        child: Row(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(AppConstants.segmentRadius)),
                boxShadow: [AppConstants.segmentShadow],
              ),
              child: IconButton(
                tooltip: 'Prethodni mjesec',
                style: style,
                icon: const Icon(LucideIcons.chevronLeft),
                onPressed: () => onShift(-1),
              ),
            ),
            Expanded(
              child: Text(
                DateFormatter.monthYear(month.year, month.month),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(AppConstants.segmentRadius)),
                boxShadow: [AppConstants.segmentShadow],
              ),
              child: IconButton(
                tooltip: 'Sljedeći mjesec',
                style: style,
                icon: const Icon(LucideIcons.chevronRight),
                onPressed: () => onShift(1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pregled mjeseca za jednu valutu: prsten s procentom, preostalo i potrošeno od limita.
class _Overview extends StatelessWidget {
  const _Overview({required this.month, required this.budgets});

  final BudgetMonth month;
  final List<BudgetResponse> budgets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final currency = budgets.first.currencyCode;
    final spent = budgets.fold<int>(0, (sum, b) => sum + (b.spentAmount * 100).round());
    final limit = budgets.fold<int>(0, (sum, b) => sum + (b.limitAmount * 100).round());
    final percent = limit == 0 ? 0 : spent * 100 ~/ limit;
    final state = BudgetState.of(spent, limit);
    final today = DateTime.now();
    // Dani do kraja mjeseca samo za tekući mjesec
    final daysLeft = month.year == today.year && month.month == today.month
        ? DateTime(today.year, today.month + 1, 0).day - today.day
        : null;
    String money(int cents) => MoneyFormatter.format(MoneyFormatter.fromCents(cents), currency: currency);

    return Container(
      padding: const EdgeInsets.all(AppConstants.summaryPadding),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusSheet),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
      spacing: AppConstants.summaryPadding,
      children: [
        SizedBox.square(
          dimension: AppConstants.overviewRingSize,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: (percent / 100).clamp(0, 1),
                strokeWidth: AppConstants.overviewRingWidth,
                strokeAlign: CircularProgressIndicator.strokeAlignInside,
                color: state.barColor(context),
                backgroundColor: scheme.surfaceContainerHigh,
              ),
              Center(child: Text('$percent %', style: theme.textTheme.titleLarge)),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(spent > limit ? 'Preko limita ovaj mjesec' : 'Preostalo ovaj mjesec', style: muted),
              Text.rich(
                TextSpan(
                  text: MoneyFormatter.centsText((limit - spent).abs()),
                  children: [TextSpan(text: ' $currency', style: theme.textTheme.titleSmall)],
                ),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: AppConstants.kpiValueSize,
                  height: AppConstants.overviewAmountLineHeight / AppConstants.kpiValueSize,
                ),
              ),
              Text.rich(
                TextSpan(
                  text: 'Potrošeno ',
                  children: [
                    TextSpan(
                      text: MoneyFormatter.centsText(spent),
                      style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurface),
                    ),
                    TextSpan(
                      text: [' od ${money(limit)}', if (daysLeft != null) 'još ${countText(daysLeft, 'dan', 'dana', 'dana')}']
                          .join(' · '),
                    ),
                  ],
                ),
                style: muted,
              ),
            ],
          ),
        ),
      ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final items = [
      ('do ${BudgetState.nearPercent} %', colors.successDot),
      ('${BudgetState.nearPercent}–100 %', colors.warningDot),
      ('preko limita', colors.errorDot),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingSM),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: AppConstants.spacingMD,
        runSpacing: AppConstants.spacingXS,
        children: [
          for (final (label, color) in items)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppConstants.chipGap,
              children: [
                Container(
                  width: AppConstants.statusDotSize,
                  height: AppConstants.statusDotSize,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
        ],
      ),
    );
  }
}
