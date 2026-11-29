import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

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
      foregroundPainter: _DashedBorder(color: context.torvinColors.subdued),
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

/// Isprekidana ivica zaobljenog pravougaonika. Flutter `Border` nema isprekidanu liniju, pa se crtice režu s putanje
/// ivice: crtica i razmak iste dužine.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = AppConstants.dashedBorderWidth / 2;
    final border = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(inset, inset, size.width - 2 * inset, size.height - 2 * inset),
        const Radius.circular(AppConstants.radiusCard),
      ));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppConstants.dashedBorderWidth;

    for (final PathMetric metric in border.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 2 * AppConstants.dashLength) {
        canvas.drawPath(metric.extractPath(start, start + AppConstants.dashLength), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => oldDelegate.color != color;
}
