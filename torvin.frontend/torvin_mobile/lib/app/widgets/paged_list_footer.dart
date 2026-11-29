import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Dno paginirane liste: indikator dok stiže sljedeća stranica, ili kartica greške s "Pokušaj" kad nije stigla (1s).
/// Već učitani redovi ostaju iznad.
class PagedListFooter extends StatelessWidget {
  const PagedListFooter({super.key, required this.page, required this.title, required this.onRetry});

  /// Koliko piksela prije kraja liste se traži sljedeća stranica.
  static const double loadMoreThreshold = 200;

  final PagedList<Object?> page;

  /// Šta se nije učitalo ("Starije transakcije se nisu učitale"). Ispod stoji poruka servera.
  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = page.loadMoreError;

    if (page.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppConstants.spacingMD),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null) {
      final colors = context.torvinColors;
      final retryStyle = theme.textTheme.bodySmall!;
      return Padding(
        padding: const EdgeInsets.only(top: AppConstants.spacingSM),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
          decoration: BoxDecoration(
            color: colors.errorTint,
            borderRadius: BorderRadius.circular(AppConstants.radiusControl),
            border: Border.all(color: colors.errorBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: AppConstants.alertIconOffset),
                child: Icon(LucideIcons.circleAlert, size: AppConstants.listIconSize, color: colors.errorText),
              ),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(error.message, style: theme.textTheme.bodySmall?.copyWith(color: colors.neutralChip)),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.spacingRow),
              InkWell(
                onTap: onRetry,
                child: Text(
                  'Pokušaj',
                  style: retryStyle.copyWith(
                    fontWeight: FontWeight.w600,
                    height: AppConstants.alertRowLineHeight / retryStyle.fontSize!,
                    color: colors.errorText,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
