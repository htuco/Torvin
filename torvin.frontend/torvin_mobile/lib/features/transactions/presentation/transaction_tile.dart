import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Kako red pokazuje kad je transakcija bila.
enum TransactionTileDate {
  /// "05.05.2026 · 14:22": historija kartice (1g).
  dateTime,

  /// "14:22 · •••• 4821": historija grupisana po danu, gdje je datum u zaglavlju dana (1o).
  time,

  /// "Danas, 14:22", "Jučer, 09:15" ili datum: zadnje transakcije na Početnoj (1b).
  recent,
}

/// Red historije: smjer kao ikona, druga strana, vrijeme i iznos s predznakom. Status se prikazuje samo kad
/// transakcija nije izvršena, jer je izvršena uobičajen slučaj, i to u istom redu s vremenom (1o). Dodir otvara
/// detalje. Prenos između mojih kartica nosi naziv tipa umjesto imena, a van historije kartice je neutralan (ikona
/// prenosa, iznos bez predznaka), jer ukupan balans ne mijenja.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onTap,
    this.date = TransactionTileDate.dateTime,
    this.inCardHistory = false,
  });

  final TransactionResponse transaction;
  final VoidCallback onTap;

  final TransactionTileDate date;

  /// Red je u historiji jedne kartice, pa i prenos između mojih kartica ima smjer: s te kartice ili na nju.
  final bool inCardHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.torvinColors;
    final sent = transaction.direction == TransactionDirection.sent;
    final neutral = transaction.isOwnCardTransfer && !inCardHistory;
    // Naslov i iznos su 15 s visinom reda 20, kao red liste u dizajnu
    final rowHeight = AppConstants.listRowLineHeight / theme.textTheme.bodyLarge!.fontSize!;
    final myCard = transaction.myCardLast4Digits;
    final subtitle = switch (date) {
      TransactionTileDate.dateTime => DateFormatter.dateTime(transaction.createdAt),
      TransactionTileDate.time =>
        [DateFormatter.time(transaction.createdAt), if (myCard != null) CardResponse.mask(myCard)].join(' · '),
      TransactionTileDate.recent => DateFormatter.recent(transaction.createdAt),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.spacingMD, vertical: AppConstants.spacingRow),
        child: Row(
          children: [
            Container(
              width: AppConstants.listIconBox,
              height: AppConstants.listIconBox,
              decoration: BoxDecoration(
                // Poslana je neutralna, a primljena zelena (1b, 1o)
                color: sent || neutral ? scheme.surfaceContainerHigh : colors.successTint,
                borderRadius: BorderRadius.circular(AppConstants.radiusControl),
              ),
              child: Icon(
                neutral
                    ? LucideIcons.arrowLeftRight
                    : (sent ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft),
                size: AppConstants.listIconSize,
                color: sent || neutral ? scheme.onSurface : colors.successText,
              ),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.isOwnCardTransfer ? transaction.transactionTypeName : transaction.counterpartyName,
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
                      Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      if (!transaction.isCompleted)
                        StatusLabel(
                          label: transaction.transactionStatusName,
                          tone: TransactionAppearance.tone(transaction.transactionStatusCode),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            MoneyText(
              neutral ? transaction.amount : transaction.signedAmount,
              currency: transaction.currencyCode,
              signed: !neutral,
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, height: rowHeight),
            ),
          ],
        ),
      ),
    );
  }
}
