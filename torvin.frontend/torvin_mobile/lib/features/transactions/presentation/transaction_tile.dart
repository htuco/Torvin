import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

import 'category_icon.dart';

/// Kako red pokazuje kad je transakcija bila.
enum TransactionTileDate {
  /// "05.05. · 14:22", a izvan tekuće godine s godinom: historija kartice (v3 §5).
  dateTime,

  /// "14:22 · •••• 4821": historija grupisana po danu, gdje je datum u zaglavlju dana (1o).
  time,

  /// "Danas, 14:22", "Jučer, 09:15" ili datum: transakcije u razgovoru s Vinom.
  recent,

  /// "Primljeno · •••• 4821": Početna, gdje je datum u zaglavlju grupe (v3 §3).
  direction,
}

/// Red historije: kategorija ili inicijali, druga strana, vrijeme i iznos s predznakom. Status se prikazuje samo kad
/// transakcija nije izvršena, jer je izvršena uobičajen slučaj, i to u istom redu s vremenom (1o). Dodir otvara
/// detalje. Prenos između mojih kartica nosi naziv tipa umjesto imena, a van historije kartice je neutralan (ikona
/// prenosa, iznos bez predznaka), jer ukupan balans ne mijenja. Dopuna isto nosi naziv tipa, ali je priliv.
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
      TransactionTileDate.dateTime =>
        '${_day(transaction.createdAt)} · ${DateFormatter.time(transaction.createdAt)}',
      TransactionTileDate.time =>
        [DateFormatter.time(transaction.createdAt), if (myCard != null) CardResponse.mask(myCard)].join(' · '),
      TransactionTileDate.recent => DateFormatter.recent(transaction.createdAt),
      TransactionTileDate.direction => [
        transaction.direction == TransactionDirection.sent ? 'Poslano' : 'Primljeno',
        if (myCard != null) CardResponse.mask(myCard),
      ].join(' · '),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMD,
          vertical: AppConstants.transactionRowPadding,
        ),
        child: Row(
          children: [
            // Ikona kategorije, a bez nje inicijali druge strane. Smjer daju boja i predznak (v3 §1)
            Container(
              width: AppConstants.transactionRowAvatar,
              height: AppConstants.transactionRowAvatar,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sent || neutral ? scheme.surfaceContainerHigh : colors.successTint,
                shape: BoxShape.circle,
              ),
              child: _avatar(context, sent || neutral ? colors.neutralChip : colors.successChip),
            ),
            const SizedBox(width: AppConstants.spacingRow),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.title,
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
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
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
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                height: rowHeight,
                color: neutral ? scheme.onSurface : (sent ? colors.errorText : colors.successText),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _day(DateTime value) => value.toLocal().year == DateTime.now().year
      ? DateFormatter.shortDate(value)
      : DateFormatter.date(value);

  Widget _avatar(BuildContext context, Color color) {
    final icon = switch (transaction.transactionCategoryName) {
      _ when transaction.isOwnCardTransfer => LucideIcons.arrowLeftRight,
      _ when transaction.isTopUp => LucideIcons.plus,
      final category? => categoryIcon(category),
      null => null,
    };
    if (icon != null) {
      return Icon(icon, size: AppConstants.listIconSize, color: color);
    }
    final initials = [transaction.counterpartyFirstName, transaction.counterpartyLastName]
        .where((part) => part.isNotEmpty)
        .map((part) => part[0])
        .join()
        .toUpperCase();
    return Text(
      initials,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
    );
  }
}
