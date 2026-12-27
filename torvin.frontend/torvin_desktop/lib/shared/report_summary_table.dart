import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import 'report_summary_response.dart';

/// Zbirovi izvještaja: red po grupi s brojem i iznosom, pa ukupno po valuti.
class ReportSummaryTable extends StatelessWidget {
  const ReportSummaryTable({super.key, required this.summary});

  final ReportSummaryResponse summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final strong = theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in summary.groups)
          Padding(
            padding: const EdgeInsets.only(bottom: AppConstants.spacingSM),
            child: Row(
              children: [
                Expanded(child: Text('${group.label} (${CountFormatter.format(group.count)})', style: secondary)),
                const SizedBox(width: AppConstants.spacingSM),
                Text(MoneyFormatter.format(group.amount, currency: group.currencyCode), style: secondary),
              ],
            ),
          ),
        const Divider(),
        const SizedBox(height: AppConstants.spacingSM),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text('Ukupno (${CountFormatter.format(summary.count)})', style: strong)),
            const SizedBox(width: AppConstants.spacingSM),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final total in summary.totals)
                  Text(MoneyFormatter.format(total.total, currency: total.currencyCode), style: strong),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
