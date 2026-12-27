import 'package:material_ui/material_ui.dart';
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

/// "Čeka na obradu" (v3 §5): kartica 320 desno od grafikona, red po modulu sa sivom ikonom i stanjem u boji tona.
class PendingQueueCard extends StatelessWidget {
  const PendingQueueCard({super.key, required this.items});

  final List<PendingQueueItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PanelCard(
      child: Padding(
        padding: AppConstants.pendingQueuePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Čeka na obradu', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppConstants.pendingQueueTitleGap),
            for (final item in items) ...[
              InkWell(
                onTap: item.onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppConstants.pendingQueueRowPadding),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: scheme.surfaceContainerHigh)),
                  ),
                  child: Row(
                    children: [
                      Icon(item.icon, size: AppConstants.navIconSize, color: scheme.onSurfaceVariant),
                      const SizedBox(width: AppConstants.spacingRow),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                            Text(
                              item.state,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: item.tone == StatusTone.error
                                    ? context.torvinColors.errorText
                                    : context.torvinColors.warningText,
                              ),
                            ),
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
