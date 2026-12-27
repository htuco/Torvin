import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/progress_bar.dart';
import '../data/savings_goal_response.dart';
import 'savings_text.dart';

/// Kartica cilja (v3 §9): naziv i rok, ušteđeno od cilja s procentom, traka i "+ Uplati". Dodir otvara detalje, gdje
/// su izmjena i brisanje.
class SavingsGoalTile extends StatelessWidget {
  const SavingsGoalTile({super.key, required this.goal, required this.onTap, required this.onDeposit});

  final SavingsGoalResponse goal;
  final VoidCallback onTap;
  final VoidCallback onDeposit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    const radius = BorderRadius.all(Radius.circular(AppConstants.radiusCard));

    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: scheme.outline)),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppConstants.spacingRow,
            children: [
              Row(
                spacing: AppConstants.spacingRow,
                children: [
                  Container(
                    width: AppConstants.listIconBox,
                    height: AppConstants.listIconBox,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                    ),
                    child: Icon(LucideIcons.target, size: AppConstants.listIconSize, color: scheme.primary),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          goal.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(goal.deadlineText ?? 'Nema roka', style: muted),
                      ],
                    ),
                  ),
                  if (goal.isAchieved) const StatusLabel(label: 'Dostignut', tone: StatusTone.success),
                  Icon(LucideIcons.chevronRight, size: AppConstants.iconSize, color: scheme.onSurfaceVariant),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: AppConstants.spacingSM,
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: MoneyFormatter.centsText((goal.currentAmount * 100).round()),
                        style: theme.textTheme.headlineSmall,
                        children: [
                          TextSpan(
                            text: ' / ${MoneyFormatter.format(goal.targetAmount, currency: goal.currencyCode)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Text('${goal.percent} %', style: theme.textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
              ProgressBar(
                percent: goal.percent,
                color: goal.isAchieved ? context.torvinColors.successDot : scheme.primary,
              ),
              Row(
                spacing: AppConstants.spacingSM,
                children: [
                  Expanded(
                    child: Text(
                      goal.isAchieved
                          ? 'Cilj je dostignut'
                          : 'Još ${MoneyFormatter.format(goal.remainingAmount, currency: goal.currencyCode)} do cilja',
                      style: muted,
                    ),
                  ),
                  if (!goal.isAchieved)
                    TextButton.icon(
                      onPressed: onDeposit,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, AppConstants.compactButtonHeight),
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                      ),
                      icon: const Icon(LucideIcons.plus, size: AppConstants.filterIconSize),
                      label: const Text('Uplati'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
