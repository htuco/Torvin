import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/progress_bar.dart';
import '../../budget/data/budget_response.dart';
import '../../budget/presentation/budget_text.dart';
import '../../savings/data/savings_goal_response.dart';
import '../../savings/presentation/savings_text.dart';

/// Kartice napretka na Početnoj (1b), u dvije kolone ispod karusela: "Štednja" s najbližim ciljem i "Budžet" s
/// budžetom tekućeg mjeseca. Dodir otvara modul (1b: "Štednja i Budžet se otvaraju s kartica napretka").
class ProgressCards extends StatelessWidget {
  const ProgressCards({super.key, required this.topSavingsGoal, required this.monthBudget});

  final SavingsGoalResponse? topSavingsGoal;
  final DashboardBudgetResponse? monthBudget;

  @override
  Widget build(BuildContext context) {
    // Kartice su iste visine i kad se tekst prelomi, kao ćelije mreže u 1b
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _SavingsCard(goal: topSavingsGoal)),
          const SizedBox(width: AppConstants.spacingRow),
          Expanded(child: _BudgetCard(budget: monthBudget)),
        ],
      ),
    );
  }
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.goal});

  final SavingsGoalResponse? goal;

  @override
  Widget build(BuildContext context) {
    final goal = this.goal;
    final theme = Theme.of(context);
    return _ProgressCard(
      icon: LucideIcons.piggyBank,
      title: goal == null ? 'Štednja' : 'Štednja · ${goal.name}',
      onTap: () => context.push(AppRoutes.savings),
      children: goal == null
          ? [
              Text('Nema aktivnog cilja', style: _ProgressCard.amountStyle(theme)),
              Text('Dodirnite da napravite cilj.', style: FieldNote.captionStyle(theme)),
            ]
          : [
              MoneyText(goal.currentAmount, currency: goal.currencyCode, style: _ProgressCard.amountStyle(theme)),
              ProgressBar(percent: goal.percent, color: context.torvinColors.successDot),
              Text(goal.progressText, style: FieldNote.captionStyle(theme)),
            ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.budget});

  final DashboardBudgetResponse? budget;

  @override
  Widget build(BuildContext context) {
    final budget = this.budget;
    final theme = Theme.of(context);
    return _ProgressCard(
      icon: LucideIcons.chartPie,
      title: budget == null ? 'Budžet' : 'Budžet · ${DateFormatter.monthName(budget.month)}',
      onTap: () => context.push(AppRoutes.budget),
      children: budget == null
          ? [
              Text('Nema budžeta', style: _ProgressCard.amountStyle(theme)),
              Text('Dodirnite da postavite limit.', style: FieldNote.captionStyle(theme)),
            ]
          : [
              MoneyText(budget.spentAmount, currency: budget.currencyCode, style: _ProgressCard.amountStyle(theme)),
              ProgressBar(percent: budget.percent, color: budget.state.barColor(context)),
              // Tačka 8 i razmak 6 kao u 1b, a ne mjere reda liste
              StatusLabel(
                label: budget.state.label,
                tone: budget.state.tone,
                dotSize: AppConstants.statusDotSize,
                gap: AppConstants.chipGap,
              ),
            ],
    );
  }
}

/// Kartica iz 1b: podloga, ivica, zaobljenje 20 i sjena kartice, padding 16, razmak 8; naslov 13/500 sekundarni s
/// ikonom 16 u primarnoj boji, iznos 16/600.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.icon, required this.title, required this.onTap, required this.children});

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final List<Widget> children;

  static TextStyle? amountStyle(ThemeData theme) => theme.textTheme.titleMedium;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const radius = BorderRadius.all(Radius.circular(AppConstants.radiusCard));

    return DecoratedBox(
      decoration: const BoxDecoration(borderRadius: radius, boxShadow: [AppConstants.cardShadow]),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.spacingMD),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, size: AppConstants.progressIconSize, color: scheme.primary),
                    const SizedBox(width: AppConstants.spacingSM),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FieldNote.labelStyle(theme),
                      ),
                    ),
                  ],
                ),
                for (final child in children) ...[const SizedBox(height: AppConstants.spacingSM), child],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
