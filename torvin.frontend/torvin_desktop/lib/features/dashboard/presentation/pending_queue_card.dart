import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';

/// Stavka "Čeka na obradu": modul, stanje s tačkom, broj i (kad modul postoji) prelaz na njega.
class PendingQueueItem {
  const PendingQueueItem({
    required this.label,
    required this.icon,
    required this.state,
    required this.tone,
    required this.count,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final String state;
  final StatusTone tone;
  final int count;

  /// `null` dok ekran modula ne postoji.
  final VoidCallback? onTap;
}

/// "Čeka na obradu" (2a): kartica 320 desno od grafikona, red po modulu s ikonom u kućici 36.
class PendingQueueCard extends StatelessWidget {
  const PendingQueueCard({super.key, required this.items});

  final List<PendingQueueItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PanelCard(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.detailsPanelPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Čeka na obradu', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppConstants.pendingQueueTitleGap),
            for (final (index, item) in items.indexed) ...[
              if (index > 0) const SizedBox(height: AppConstants.spacingXS),
              InkWell(
                onTap: item.onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppConstants.pendingQueueRowPadding),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: scheme.surfaceContainerHigh)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: AppConstants.pendingQueueIconBox,
                        height: AppConstants.pendingQueueIconBox,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(AppConstants.radiusIcon),
                        ),
                        child: Icon(item.icon, size: AppConstants.iconSize, color: scheme.onSurface),
                      ),
                      const SizedBox(width: AppConstants.spacingRow),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                            StatusLabel(label: item.state, tone: item.tone, gap: AppConstants.chipGap),
                          ],
                        ),
                      ),
                      Text(
                        CountFormatter.format(item.count),
                        style: theme.textTheme.titleLarge?.copyWith(fontSize: AppConstants.pendingQueueCountSize),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
