import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../data/notification_response.dart';

/// Red liste obavijesti u mjerama reda historije (1o): ikona vrste u kutiji 40, naslov, poruka do tri reda i vrijeme.
/// Nepročitana ima naslov 600 i tačku primarne boje desno, a pročitana naslov 500.
class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.notification, required this.onTap});

  final NotificationResponse notification;
  final VoidCallback onTap;

  static IconData iconOf(NotificationType type) => switch (type) {
    NotificationType.transactionReceived => LucideIcons.arrowDownLeft,
    NotificationType.transactionSent => LucideIcons.arrowUpRight,
    NotificationType.moneyRequest => LucideIcons.handCoins,
    NotificationType.transactionReversed => LucideIcons.rotateCcw,
    NotificationType.standingOrderExecuted => LucideIcons.repeat,
    NotificationType.savingsGoalReached => LucideIcons.piggyBank,
    NotificationType.cardBlocked || NotificationType.cardStatusChanged => LucideIcons.creditCard,
    NotificationType.system => LucideIcons.newspaper,
    _ => LucideIcons.bell,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final unread = !notification.isRead;
    // Primljena uplata ima zelenu kutiju kao u historiji (1o), a ostale vrste neutralnu
    final received = notification.type == NotificationType.transactionReceived;
    final colors = context.torvinColors;
    // Naslov je 15 s visinom reda 20, kao red liste u dizajnu
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;

    return Semantics(
      label: unread ? 'Nepročitano' : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
          // Ikona stoji uz vrh, jer red ima do pet linija (red historije je jednolinijski i centriran)
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppConstants.listIconBox,
                height: AppConstants.listIconBox,
                decoration: BoxDecoration(
                  color: received ? colors.successTint : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppConstants.radiusControl),
                ),
                child: Icon(
                  iconOf(notification.type),
                  size: AppConstants.listIconSize,
                  color: received ? colors.successText : scheme.onSurface,
                ),
              ),
              const SizedBox(width: AppConstants.spacingRow),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: unread ? FontWeight.w600 : FontWeight.w500,
                              height: rowHeight,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: AppConstants.spacingSM),
                          Container(
                            width: AppConstants.statusDotSize,
                            height: AppConstants.statusDotSize,
                            decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
                          ),
                        ],
                      ],
                    ),
                    Text(notification.message, maxLines: 5, overflow: TextOverflow.ellipsis, style: muted),
                    const SizedBox(height: AppConstants.statusRowGap),
                    Text(DateFormatter.recentTime(notification.createdAt), style: muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
