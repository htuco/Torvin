import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/progress_bar.dart';
import '../data/budget_response.dart';
import 'budget_text.dart';

/// Red liste budžeta, kao red cilja štednje: kategorija i potrošeno, traka u boji stanja, pa procenat od limita i
/// stanje riječju. Dodir otvara izmjenu limita.
class BudgetTile extends StatelessWidget {
  const BudgetTile({super.key, required this.budget, required this.onTap});

  final BudgetResponse budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;
    final secondary = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    budget.categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: rowHeight),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingRow),
                MoneyText(
                  budget.spentAmount,
                  currency: budget.currencyCode,
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, height: rowHeight),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSM),
            ProgressBar(percent: budget.percent, color: budget.state.barColor(context)),
            const SizedBox(height: AppConstants.spacingSM),
            Wrap(
              spacing: AppConstants.spacingSM,
              runSpacing: AppConstants.statusRowGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(budgetProgressText(budget.percent, budget.limitAmount, budget.currencyCode), style: secondary),
                StatusLabel(label: budget.state.label, tone: budget.state.tone),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
