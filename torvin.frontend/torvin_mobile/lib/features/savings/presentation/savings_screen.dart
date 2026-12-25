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
import '../../cards/data/card_providers.dart';
import '../data/savings_goal_response.dart';
import '../data/savings_providers.dart';
import 'savings_goal_tile.dart';
import 'savings_move_dialog.dart';

/// Moji ciljevi štednje: aktivni (podrazumijevano, jer se na njih uplaćuje), dostignuti ili svi.
class SavingsScreen extends ConsumerStatefulWidget {
  const SavingsScreen({super.key});

  @override
  ConsumerState<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends ConsumerState<SavingsScreen> {
  bool? _achieved = false;

  /// Dok se kartice za uplatu učitavaju, drugi dodir ne otvara još jedan dijalog.
  bool _openingDeposit = false;

  void _newGoal() => context.push(AppRoutes.newSavingsGoal);

  /// "+ Uplati" otvara isti dijalog kao na detaljima, s mojom aktivnom karticom u valuti cilja.
  Future<void> _deposit(SavingsGoalResponse goal) async {
    if (_openingDeposit) {
      return;
    }
    _openingDeposit = true;
    // `autoDispose` provider bi se bez pretplate ugasio dok se još učitava
    final subscription = ref.listenManual(activeCardsProvider, (_, _) {});
    final List<CardResponse> cards;
    try {
      cards = (await ref.read(activeCardsProvider.future)).where((c) => c.currencyCode == goal.currencyCode).toList();
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
      return;
    } finally {
      subscription.close();
      _openingDeposit = false;
    }
    if (!mounted) {
      return;
    }
    if (cards.isEmpty) {
      showTorvinSnackBar(context, 'Nemate aktivnu karticu u valuti ${goal.currencyCode}.', isError: true);
      return;
    }

    final repository = ref.read(savingsRepositoryProvider);
    var cardId = 0;
    final moved = await showSavingsMoveDialog(
      context,
      deposit: true,
      goalName: goal.name,
      currency: goal.currencyCode,
      cards: cards,
      onMove: (card, cents) async {
        cardId = card;
        await repository.deposit(goal.id, cardId: card, amountCents: cents);
      },
    );
    if (!mounted) {
      return;
    }
    refreshSavings(ref);
    if (moved) {
      refreshCards(ref, cardId: cardId);
      showTorvinSnackBar(context, 'Uplata na „${goal.name}” je uspjela.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final achieved = _achieved;
    final goals = ref.watch(savingsGoalListProvider(achieved));

    return Scaffold(
      appBar: AppBar(
        // Sjena crvenog "+" izlazi ispod zaglavlja
        clipBehavior: Clip.none,
        title: const Text('Štednja'),
        actions: [
          HeaderAddButton(tooltip: 'Novi cilj', onPressed: _newGoal),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppConstants.cardDetailsTop),
          const _Summary(),
          TorvinSegmented<bool?>(
            options: const [('Aktivni', false), ('Dostignuti', true), ('Svi', null)],
            selected: achieved,
            onSelected: (value) => setState(() => _achieved = value),
          ),
          const SizedBox(height: AppConstants.filterSheetGap),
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
          for (final goal in page.items) ...[
            SavingsGoalTile(
              goal: goal,
              onTap: () => context.push(AppRoutes.savingsGoalDetails(goal.id)),
              onDeposit: () => _deposit(goal),
            ),
            const SizedBox(height: AppConstants.spacingRow),
          ],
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

/// Sažetak (v3 §9): ukupno ušteđeno, a ispod broj aktivnih ciljeva i zbir njihovih iznosa. Valute se ne sabiraju.
class _Summary extends ConsumerWidget {
  const _Summary();

  static String _total(Iterable<(String currency, double amount)> amounts) {
    final cents = <String, int>{};
    for (final (currency, amount) in amounts) {
      cents.update(currency, (sum) => sum + (amount * 100).round(), ifAbsent: () => (amount * 100).round());
    }
    return [for (final MapEntry(:key, :value) in cents.entries) '${MoneyFormatter.centsText(value)} $key'].join(' + ');
  }

  /// Iznos velikim slovima, a valuta manja. Dijelovi su po tri: iznos, valuta i "+".
  static TextSpan _money(Iterable<(String currency, double amount)> amounts, TextStyle? currencyStyle) {
    final parts = _total(amounts).split(' ');
    return TextSpan(
      children: [
        for (final (index, part) in parts.indexed)
          TextSpan(text: index == 0 ? part : ' $part', style: index % 3 == 1 ? currencyStyle : null),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(savingsSummaryProvider).value;
    if (goals == null || goals.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w400);
    final active = goals.where((goal) => !goal.isAchieved).toList();

    Widget fact(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(label, style: muted), Text(value, style: theme.textTheme.titleMedium)],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingLG,
        0,
        AppConstants.spacingLG,
        AppConstants.spacingMD,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppConstants.summaryPadding),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppConstants.radiusSheet),
          border: Border.all(color: scheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ukupno ušteđeno', style: muted),
                      Text.rich(
                        _money(
                          [for (final goal in goals) (goal.currencyCode, goal.currentAmount)],
                          const TextStyle(fontSize: AppConstants.availableCurrencySize),
                        ),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: AppConstants.availableAmountSize,
                          height: AppConstants.availableAmountLineHeight / AppConstants.availableAmountSize,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: AppConstants.headerButtonSize,
                  height: AppConstants.headerButtonSize,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                  ),
                  child: Icon(LucideIcons.piggyBank, size: AppConstants.actionTileIconSize, color: scheme.primary),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingRow),
              child: Divider(color: scheme.surfaceContainerHigh),
            ),
            Row(
              spacing: AppConstants.spacingRow,
              children: [
                fact('Aktivni ciljevi', '${active.length}'),
                fact(
                  'Ukupan cilj',
                  active.isEmpty ? '0' : _total([for (final goal in active) (goal.currencyCode, goal.targetAmount)]),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
