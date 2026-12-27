import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/dashed_border.dart';

/// Poziv na dodavanje kartice kad korisnik nema otvorenu karticu (1d): isprekidana ivica, ikona kartice, naslov,
/// poruka i dugme s "+".
class AddCardPrompt extends StatelessWidget {
  const AddCardPrompt({super.key, required this.title, required this.message, required this.onAdd});

  final String title;
  final String message;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Ivica se crta preko kartice, jer bi je pozadina kartice inače prekrila
    return CustomPaint(
      foregroundPainter: DashedBorder(color: context.torvinColors.subdued),
      child: Container(
        padding: const EdgeInsets.all(AppConstants.spacingLG),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        ),
        child: Column(
          children: [
            Container(
              width: AppConstants.promptIconBox,
              height: AppConstants.promptIconBox,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppConstants.radiusCard),
              ),
              child: Icon(LucideIcons.creditCard, size: AppConstants.promptIconSize, color: scheme.primary),
            ),
            const SizedBox(height: AppConstants.spacingRow),
            Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppConstants.spacingRow),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppConstants.promptMessageWidth),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: AppConstants.spacingRow),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(LucideIcons.plus, size: AppConstants.buttonIconSize),
              label: const Text('Dodaj virtuelnu karticu'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zadnje transakcije bez ijedne transakcije (1d): kartica sa sivom ikonom, naslovom i porukom.
class NoTransactionsCard extends StatelessWidget {
  const NoTransactionsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingLG),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: scheme.outline),
        boxShadow: const [AppConstants.cardShadow],
      ),
      child: Column(
        children: [
          Container(
            width: AppConstants.emptyCardIconBox,
            height: AppConstants.emptyCardIconBox,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppConstants.radiusControl),
            ),
            child: Icon(LucideIcons.inbox, size: AppConstants.emptyCardIconSize, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppConstants.spacingSM),
          Text(
            'Još nema transakcija',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppConstants.spacingSM),
          Text(
            'Ovdje će se pojaviti novac koji pošaljete i primite.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
