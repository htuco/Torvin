import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../data/budget_providers.dart';
import '../data/budget_response.dart';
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
        title: const Text('Budžet'),
        actions: [
          IconButton(
            tooltip: 'Novi budžet',
            // Kvadrat 44 kao strelica lijevo (1g, 1p); razmak od ivice i veličinu ikone daje tema
            style: IconButton.styleFrom(
              fixedSize: const Size.square(AppConstants.subpageActionSize),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              // Bez providnog sloja pri pritisku, kao strelica lijevo (tema akcija zaglavlja ga inače vraća)
              overlayColor: Colors.transparent,
            ),
            icon: const Icon(LucideIcons.plus),
            onPressed: _newBudget,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppConstants.detailsTopPadding),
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
          DetailsPanel.list(
            children: [
              for (final budget in page.items)
                BudgetTile(budget: budget, onTap: () => context.push(AppRoutes.editBudget(budget.id))),
            ],
          ),
          PagedListFooter(
            page: page,
            title: 'Ostali budžeti se nisu učitali',
            onRetry: () => ref.read(budgetListProvider(_month).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}

/// Izbor mjeseca: strelice 44 lijevo i desno, a između mjesec 16/600 ("Decembar 2026").
class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({required this.month, required this.onShift});

  final BudgetMonth month;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final style = IconButton.styleFrom(
      fixedSize: const Size.square(AppConstants.subpageActionSize),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Prethodni mjesec',
            style: style,
            icon: const Icon(LucideIcons.chevronLeft),
            onPressed: () => onShift(-1),
          ),
          Expanded(
            child: Text(
              DateFormatter.monthYear(month.year, month.month),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Sljedeći mjesec',
            style: style,
            icon: const Icon(LucideIcons.chevronRight),
            onPressed: () => onShift(1),
          ),
        ],
      ),
    );
  }
}
