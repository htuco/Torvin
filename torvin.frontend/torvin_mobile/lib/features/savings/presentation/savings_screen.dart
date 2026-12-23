import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/bottom_inset.dart';
import '../../../app/widgets/details_panel.dart';
import '../../../app/widgets/filter_chips.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../data/savings_goal_response.dart';
import '../data/savings_providers.dart';
import 'savings_goal_tile.dart';

/// Moji ciljevi štednje: aktivni (podrazumijevano, jer se na njih uplaćuje), dostignuti ili svi.
class SavingsScreen extends ConsumerStatefulWidget {
  const SavingsScreen({super.key});

  @override
  ConsumerState<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends ConsumerState<SavingsScreen> {
  bool? _achieved = false;

  void _newGoal() => context.push(AppRoutes.newSavingsGoal);

  @override
  Widget build(BuildContext context) {
    final achieved = _achieved;
    final goals = ref.watch(savingsGoalListProvider(achieved));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Štednja'),
        actions: [
          IconButton(
            tooltip: 'Novi cilj',
            // Kvadrat 44 kao strelica lijevo (1g, 1p); razmak od ivice i veličinu ikone daje tema
            style: IconButton.styleFrom(
              fixedSize: const Size.square(AppConstants.subpageActionSize),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              // Bez providnog sloja pri pritisku, kao strelica lijevo (tema akcija zaglavlja ga inače vraća)
              overlayColor: Colors.transparent,
            ),
            icon: const Icon(LucideIcons.plus),
            onPressed: _newGoal,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppConstants.detailsTopPadding),
          FilterChips<bool?>(
            padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingLG),
            options: const [('Aktivni', false), ('Dostignuti', true), ('Svi', null)],
            selected: achieved,
            onSelected: (value) => setState(() => _achieved = value),
          ),
          const SizedBox(height: AppConstants.spacingMD),
          Expanded(
            child: goals.when(
              loading: () => const SkeletonList(padding: EdgeInsets.symmetric(horizontal: AppConstants.spacingLG)),
              error: (error, _) => _state(
                ErrorState.screen(
                  title: 'Ciljevi se nisu učitali',
                  message: ApiException.messageOf(error),
                  onRetry: () => ref.invalidate(savingsGoalListProvider(achieved)),
                ),
              ),
              data: (page) => page.items.isEmpty ? _state(_empty()) : _list(page),
            ),
          ),
        ],
      ),
    );
  }

  /// Stanje preko ekrana stoji iznad dna sadržaja (16), kao historija (1r).
  static Widget _state(Widget state) => Padding(
    padding: const EdgeInsets.only(bottom: AppConstants.spacingMD),
    child: state,
  );

  Widget _empty() {
    if (_achieved == true) {
      return EmptyState.screen(
        icon: LucideIcons.searchX,
        title: 'Nema dostignutih ciljeva',
        message: 'Cilj se ovdje pojavi kad ušteda dostigne ciljani iznos.',
        actionLabel: 'Prikaži aktivne',
        onAction: () => setState(() => _achieved = false),
        actionStyle: EmptyStateAction.outlined,
      );
    }

    return EmptyState.screen(
      icon: LucideIcons.piggyBank,
      title: 'Nema ciljeva štednje',
      message: 'Odredite za šta štedite i koliko, pa uplaćujte sa svoje kartice kad god želite.',
      actionLabel: 'Novi cilj',
      onAction: _newGoal,
      actionStyle: EmptyStateAction.compact,
    );
  }

  Widget _list(PagedList<SavingsGoalResponse> page) {
    return LoadMoreListener(
      onLoadMore: () => ref.read(savingsGoalListProvider(_achieved).notifier).loadMore(),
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
              for (final goal in page.items)
                SavingsGoalTile(goal: goal, onTap: () => context.push(AppRoutes.savingsGoalDetails(goal.id))),
            ],
          ),
          PagedListFooter(
            page: page,
            title: 'Stariji ciljevi se nisu učitali',
            onRetry: () => ref.read(savingsGoalListProvider(_achieved).notifier).loadMore(),
          ),
        ],
      ),
    );
  }
}
