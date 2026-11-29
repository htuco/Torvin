import 'package:flutter/material.dart';

import '../theme/app_constants.dart';

/// Kako izgleda akcija praznog stanja.
enum EmptyStateAction {
  /// Glavna akcija 48 s tekstom 15 ("Dodaj virtuelnu karticu", 1i i 1n).
  primary,

  /// Kompaktna glavna akcija 40 s tekstom 14 (prazno stanje iz DS-a, "Pošalji novac").
  compact,

  /// Obrubljena neutralna akcija 44 s tekstom 14 ("Ukloni filtere", 1o i 1r).
  outlined,
}

/// Lista ili ekran bez podataka: ikona, naslov, objašnjenje i (ako ima smisla) akcija koja to mijenja.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionStyle = EmptyStateAction.primary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EmptyStateAction actionStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actionLabel = this.actionLabel;
    final onAction = this.onAction;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppConstants.emptyIconBox,
              height: AppConstants.emptyIconBox,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppConstants.radiusCard),
              ),
              child: Icon(icon, size: AppConstants.emptyIconSize, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: AppConstants.spacingRow),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppConstants.spacingRow),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppConstants.emptyMessageWidth),
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppConstants.spacingMD),
              switch (actionStyle) {
                EmptyStateAction.primary => FilledButton(onPressed: onAction, child: Text(actionLabel)),
                EmptyStateAction.compact => FilledButton(
                    onPressed: onAction,
                    style: _secondaryStyle(theme, AppConstants.compactButtonHeight),
                    child: Text(actionLabel),
                  ),
                EmptyStateAction.outlined => OutlinedButton(
                    onPressed: onAction,
                    style: _secondaryStyle(theme, AppConstants.secondaryActionHeight),
                    child: Text(actionLabel),
                  ),
              },
            ],
          ],
        ),
      ),
    );
  }

  /// Manja akcija od dugmeta 48: zadata visina, padding 20 i tekst 14/600, a boje ostaju iz teme dugmeta.
  static ButtonStyle _secondaryStyle(ThemeData theme, double height) => ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppConstants.secondaryActionPadding)),
        textStyle: WidgetStatePropertyAll(theme.textTheme.labelLarge),
      );
}
