import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/progress_bar.dart';
import '../../transactions/presentation/category_icon.dart';
import '../data/budget_response.dart';
import 'budget_text.dart';

/// Budžet jedne kategorije (v3 §10): ikona, naziv i stanje riječju, desno potrošeno od limita, a ispod traka u boji
/// stanja. Dodir otvara izmjenu limita.
class BudgetTile extends StatelessWidget {
  const BudgetTile({super.key, required this.budget, required this.onTap});

  final BudgetResponse budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
                    child: Icon(categoryIcon(budget.categoryName), size: AppConstants.listIconSize, color: scheme.primary),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          budget.categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        StatusLabel(label: budget.state.label, tone: budget.state.tone),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        MoneyFormatter.centsText((budget.spentAmount * 100).round()),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        'od ${MoneyFormatter.format(budget.limitAmount, currency: budget.currencyCode)}',
                        style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ],
              ),
              ProgressBar(percent: budget.percent, color: budget.state.barColor(context)),
            ],
          ),
        ),
      ),
    );
  }
}
