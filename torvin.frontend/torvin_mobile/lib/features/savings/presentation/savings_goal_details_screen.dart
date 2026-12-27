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
import '../../../app/widgets/progress_bar.dart';
import '../../cards/data/card_providers.dart';
import '../../dashboard/data/dashboard_providers.dart';
import '../data/savings_goal_response.dart';
import '../data/savings_providers.dart';
import 'savings_move_dialog.dart';
import 'savings_text.dart';

/// Detalji cilja: napredak, uplata i povlačenje s moje aktivne kartice u valuti cilja, izmjena, brisanje praznog cilja
/// i historija kretanja. Pravila (valuta, balans, prazan cilj) čuva server, a ekran nedostupnu akciju sivi uz razlog.
class SavingsGoalDetailsScreen extends ConsumerStatefulWidget {
  const SavingsGoalDetailsScreen({super.key, required this.goalId});

  final int goalId;

  /// Sadržaj 4 ispod zaglavlja, 24 sa strane i 16 do dna, kao detalji transakcije (1p).
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(
    AppConstants.spacingLG,
    AppConstants.detailsTopPadding,
    AppConstants.spacingLG,
    AppConstants.spacingMD,
  );

  @override
  ConsumerState<SavingsGoalDetailsScreen> createState() => _SavingsGoalDetailsScreenState();
}

class _SavingsGoalDetailsScreenState extends ConsumerState<SavingsGoalDetailsScreen> {
  bool _busy = false;

  /// Filter historije; `null` je "Sve".
  SavingsMovementType? _type;

  /// Uplata i povlačenje mijenjaju i balans kartice, pa se osvježe i kartice i Početna.
  Future<void> _move(SavingsGoalResponse goal, List<CardResponse> cards, {required bool deposit}) async {
    final repository = ref.read(savingsRepositoryProvider);
    var cardId = 0;
    final moved = await showSavingsMoveDialog(
      context,
      deposit: deposit,
      goalName: goal.name,
      currency: goal.currencyCode,
      cards: cards,
      onMove: (card, cents) async {
        cardId = card;
        await (deposit
            ? repository.deposit(goal.id, cardId: card, amountCents: cents)
            : repository.withdraw(goal.id, cardId: card, amountCents: cents));
      },
    );
    if (!mounted) {
      return;
    }
    refreshSavings(ref);
    if (moved) {
      refreshCards(ref, cardId: cardId);
      showTorvinSnackBar(
        context,
        deposit ? 'Uplata na „${goal.name}” je uspjela.' : 'Novac je povučen s „${goal.name}”.',
      );
    }
  }

  /// Brisanje je nepovratno, pa ide potvrda (upute §6). Server briše samo prazan cilj.
  Future<void> _delete(SavingsGoalResponse goal) async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.trash2,
      destructive: true,
      title: 'Obrisati cilj „${goal.name}”?',
      message: 'Cilj i njegova historija nestaju iz liste. Na cilju nema novca, pa se ništa ne gubi.',
      confirmLabel: 'Obriši cilj',
    );
    if (!confirmed || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(savingsRepositoryProvider).delete(goal.id);
      if (mounted) {
        showTorvinSnackBar(context, 'Cilj „${goal.name}” je obrisan.');
        context.pop();
        // Obrisan cilj se ne traži ponovo (404 dok ekran odlazi), nego samo lista, Početna i
        // historija kartica, iz koje se više ne otvara
        ref.invalidate(savingsGoalListProvider);
        ref.invalidate(savingsSummaryProvider);
        ref.invalidate(dashboardProvider);
        ref.invalidate(cardMovementsProvider);
      }
    } on ApiException catch (error) {
      if (mounted) {
        refreshSavings(ref);
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = ref.watch(savingsGoalProvider(widget.goalId));
    return Scaffold(
      appBar: AppBar(title: const Text('Cilj štednje')),
      body: goal.when(
        loading: () => const SkeletonList(blocks: 1, padding: SavingsGoalDetailsScreen._padding),
        error: (error, _) => ErrorState.screen(
          title: 'Cilj se nije učitao',
          message: ApiException.messageOf(error),
          onRetry: () => ref.invalidate(savingsGoalProvider(widget.goalId)),
        ),
        data: _details,
      ),
    );
  }

  Widget _details(SavingsGoalResponse goal) {
    final deadline = goal.deadline;
    final achievedAt = goal.achievedAt;
    String money(double amount) => MoneyFormatter.format(amount, currency: goal.currencyCode);

    return LoadMoreListener(
      onLoadMore: () => ref.read(savingsMovementsProvider((goalId: goal.id, type: _type)).notifier).loadMore(),
      child: ListView(
        padding: SavingsGoalDetailsScreen._padding.withBottomInset(context),
        children: [
          _Header(goal: goal),
          const SizedBox(height: AppConstants.spacingMD),
          DetailsPanel(
            children: [
              DetailsRow.text(icon: LucideIcons.target, label: 'Cilj', text: money(goal.targetAmount)),
              DetailsRow.text(icon: LucideIcons.piggyBank, label: 'Ušteđeno', text: money(goal.currentAmount)),
              DetailsRow.text(icon: LucideIcons.hourglass, label: 'Preostalo', text: money(goal.remainingAmount)),
              DetailsRow.text(
                icon: LucideIcons.calendar,
                label: 'Rok',
                text: deadline == null ? 'Bez roka' : DateFormatter.date(deadline),
              ),
              if (achievedAt != null)
                DetailsRow.text(icon: LucideIcons.badgeCheck, label: 'Dostignut', text: DateFormatter.date(achievedAt)),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMD),
          _Actions(
            goal: goal,
            busy: _busy,
            onMove: (cards, {required deposit}) => _move(goal, cards, deposit: deposit),
            onEdit: () => context.push(AppRoutes.editSavingsGoal(goal.id)),
            onDelete: () => _delete(goal),
          ),
          const SizedBox(height: AppConstants.detailsBlockGap),
          const SectionHeader(title: 'Historija'),
          const SizedBox(height: AppConstants.spacingRow),
          _Movements(
            goalId: goal.id,
            currency: goal.currencyCode,
            type: _type,
            onType: (type) => setState(() => _type = type),
          ),
        ],
      ),
    );
  }
}

/// Zaglavna kartica kao 1p: naziv, ušteđeno 32/40, ciljani iznos i traka napretka, a dostignut cilj i oznaku.
class _Header extends StatelessWidget {
  const _Header({required this.goal});

  final SavingsGoalResponse goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const gap = SizedBox(height: AppConstants.spacingSM);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingLG, horizontal: AppConstants.spacingMD),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      child: Column(
        children: [
          Text(
            goal.name,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
          gap,
          MoneyText(
            goal.currentAmount,
            currency: goal.currencyCode,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: AppConstants.transactionAmountSize,
              height: AppConstants.transactionAmountLineHeight / AppConstants.transactionAmountSize,
            ),
          ),
          gap,
          ProgressBar(percent: goal.percent, color: context.torvinColors.successDot),
          gap,
          Text(goal.progressText, style: FieldNote.captionStyle(theme)),
          if (goal.isAchieved) ...[gap, const StatusChip(label: 'Dostignut', tone: StatusTone.success)],
        ],
      ),
    );
  }
}

/// Uplati (puno) i Povuci (obrubljeno) s mojim aktivnim karticama u valuti cilja, Izmijeni, pa Obriši cilj. Bez kartice
/// u valuti cilja uplata i povlačenje su sivi uz razlog, povlačenje praznog cilja isto, a cilj s novcem se ne briše.
class _Actions extends ConsumerWidget {
  const _Actions({
    required this.goal,
    required this.busy,
    required this.onMove,
    required this.onEdit,
    required this.onDelete,
  });

  final SavingsGoalResponse goal;
  final bool busy;
  final void Function(List<CardResponse> cards, {required bool deposit}) onMove;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeCards = ref.watch(activeCardsProvider);
    final cards = activeCards.value?.where((card) => card.currencyCode == goal.currencyCode).toList();
    final noCard = cards != null && cards.isEmpty;
    final empty = goal.currentAmount <= 0;
    VoidCallback? when(bool allowed, VoidCallback onTap) => busy || !allowed ? null : onTap;
    final canMove = cards != null && cards.isNotEmpty;
    const smallGap = SizedBox(height: AppConstants.spacingSM);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: when(canMove, () => onMove(cards!, deposit: true)),
          icon: const Icon(LucideIcons.plus, size: AppConstants.iconSize),
          label: const Text('Uplati'),
        ),
        smallGap,
        OutlinedButton.icon(
          onPressed: when(canMove && !empty, () => onMove(cards!, deposit: false)),
          icon: const Icon(LucideIcons.minus, size: AppConstants.iconSize),
          label: const Text('Povuci'),
        ),
        smallGap,
        OutlinedButton.icon(
          onPressed: when(true, onEdit),
          icon: const Icon(LucideIcons.pencil, size: AppConstants.iconSize),
          label: const Text('Izmijeni'),
        ),
        if (noCard) ...[smallGap, InfoNote('Uplata i povlačenje traže aktivnu karticu u valuti ${goal.currencyCode}.')],
        if (canMove && empty) ...[smallGap, const InfoNote('Na cilju još nema novca za povlačenje.')],
        if (activeCards.hasError) ...[
          smallGap,
          InfoNote('Kartice se nisu učitale. ${ApiException.messageOf(activeCards.error!)}'),
        ],
        smallGap,
        // Tekstualno dugme 44 ispod, kao "Otkaži nalog" (28) i "Otkaži dodavanje" (16c)
        TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(AppConstants.secondaryActionHeight),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: when(empty, onDelete),
          icon: const Icon(LucideIcons.trash2, size: AppConstants.iconSize),
          label: const Text('Obriši cilj'),
        ),
        if (!empty)
          InfoNote(
            'Cilj s novcem se ne briše. Prvo povucite '
            '${MoneyFormatter.format(goal.currentAmount, currency: goal.currencyCode)} s cilja.',
          ),
      ],
    );
  }
}

/// Uplate i povlačenja, najnovija prva. Uplata je "+" (novac ulazi na cilj), povlačenje "−".
class _Movements extends ConsumerWidget {
  const _Movements({required this.goalId, required this.currency, required this.type, required this.onType});

  final int goalId;

  /// Kretanje nema svoju valutu: uvijek je u valuti cilja.
  final String currency;
  final SavingsMovementType? type;
  final ValueChanged<SavingsMovementType?> onType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = savingsMovementsProvider((goalId: goalId, type: type));
    final movements = ref.watch(provider);
    // Prazna historija nema šta filtrirati
    final empty = type == null && (movements.value?.items.isEmpty ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!empty) ...[
          TorvinSegmented<SavingsMovementType?>(
            padding: EdgeInsets.zero,
            options: const [
              ('Sve', null),
              ('Uplate', SavingsMovementType.deposit),
              ('Povlačenja', SavingsMovementType.withdrawal),
            ],
            selected: type,
            onSelected: onType,
          ),
          const SizedBox(height: AppConstants.spacingRow),
        ],
        _list(ref, provider, movements),
      ],
    );
  }

  Widget _list(
    WidgetRef ref,
    AsyncNotifierProvider<SavingsMovements, PagedList<SavingsMovementResponse>> provider,
    AsyncValue<PagedList<SavingsMovementResponse>> movements,
  ) {
    return movements.when(
      loading: () => const SkeletonPanel(),
      error: (error, _) => ErrorState(
        title: 'Historija se nije učitala',
        message: ApiException.messageOf(error),
        onRetry: () => ref.invalidate(provider),
      ),
      data: (page) => page.items.isEmpty
          ? switch (type) {
              null => const EmptyState(
                icon: LucideIcons.history,
                title: 'Još nema uplata',
                message: 'Svaka uplata i povlačenje pojaviće se ovdje.',
              ),
              final type => EmptyState(
                icon: LucideIcons.searchX,
                title: type == SavingsMovementType.deposit ? 'Nema uplata' : 'Nema povlačenja',
                message: 'Nijedno kretanje na ovom cilju nije te vrste.',
                actionLabel: 'Prikaži sve',
                onAction: () => onType(null),
                actionStyle: EmptyStateAction.outlined,
              ),
            }
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DetailsPanel.list(
                  children: [for (final movement in page.items) _MovementTile(movement: movement, currency: currency)],
                ),
                PagedListFooter(
                  page: page,
                  title: 'Starija kretanja se nisu učitala',
                  onRetry: () => ref.read(provider.notifier).loadMore(),
                ),
              ],
            ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.movement, required this.currency});

  final SavingsMovementResponse movement;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;
    final deposit = movement.isDeposit;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deposit ? 'Uplata' : 'Povlačenje',
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: rowHeight),
                ),
                Text(
                  '${movement.cardLabel} · ${DateFormatter.recent(movement.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppConstants.spacingRow),
          MoneyText(
            deposit ? movement.amount : -movement.amount,
            currency: currency,
            signed: true,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, height: rowHeight),
          ),
        ],
      ),
    );
  }
}
