import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/progress_bar.dart';
import '../data/savings_goal_response.dart';
import 'savings_text.dart';

/// Red liste ciljeva: naziv i ušteđeno, traka napretka (1b), pa procenat od ciljanog i rok. Dostignut cilj ima oznaku
/// umjesto roka. Dodir otvara detalje.
class SavingsGoalTile extends StatelessWidget {
  const SavingsGoalTile({super.key, required this.goal, required this.onTap});

  final SavingsGoalResponse goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.torvinColors;
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;
    final secondary = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final deadline = goal.deadlineText;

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
                    goal.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: rowHeight),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingRow),
                MoneyText(
                  goal.currentAmount,
                  currency: goal.currencyCode,
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, height: rowHeight),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSM),
            ProgressBar(percent: goal.percent, color: colors.successDot),
            const SizedBox(height: AppConstants.spacingSM),
            Wrap(
              spacing: AppConstants.spacingSM,
              runSpacing: AppConstants.statusRowGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text([goal.progressText, ?deadline].join(' · '), style: secondary),
                if (goal.isAchieved) const StatusLabel(label: 'Dostignut', tone: StatusTone.success),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
