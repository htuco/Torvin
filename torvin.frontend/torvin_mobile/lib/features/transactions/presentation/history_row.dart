import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Red historije (1o, v3 §1): krug 42, naslov, vrijeme i iznos desno. Isti je za transakciju i za štednju na kartici.
/// Boju kruga i iznosa daje smjer: priliv je zelen, odliv crven iznos na sivom krugu, a neutralan red nema predznak.
class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.currency,
    required this.avatar,
    required this.onTap,
    this.neutral = false,
    this.status,
  });

  final String title;
  final String subtitle;

  /// S predznakom, a za neutralan red bez njega.
  final double amount;
  final String currency;

  /// Ikona ili inicijali u krugu, u boji koju daje smjer.
  final Widget Function(Color color) avatar;

  /// `null` kad red nema svoj ekran.
  final VoidCallback? onTap;
  final bool neutral;
  final Widget? status;

  /// "05.05. · 14:22", a izvan tekuće godine s godinom.
  static String dateTime(DateTime value) {
    final day = value.toLocal().year == DateTime.now().year ? DateFormatter.shortDate(value) : DateFormatter.date(value);
    return '$day · ${DateFormatter.time(value)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final incoming = !neutral && amount >= 0;
    final status = this.status;
    // Naslov i iznos su 15 s visinom reda 20, kao red liste u dizajnu
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMD,
          vertical: AppConstants.transactionRowPadding,
        ),
        child: Row(
          children: [
            Container(
              width: AppConstants.transactionRowAvatar,
              height: AppConstants.transactionRowAvatar,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: incoming ? colors.successTint : scheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: avatar(incoming ? colors.successChip : colors.neutralChip),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: rowHeight),
                  ),
                  // Na uskom ekranu status prelazi u novi red umjesto da izađe preko ivice
                  Wrap(
                    spacing: AppConstants.spacingSM,
                    runSpacing: AppConstants.statusRowGap,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      ?status,
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            MoneyText(
              amount,
              currency: currency,
              signed: !neutral,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                height: rowHeight,
                color: neutral ? scheme.onSurface : (incoming ? colors.successText : colors.errorText),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
