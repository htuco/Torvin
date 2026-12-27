import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/widgets/photo_avatar.dart';
import 'category_icon.dart';
import 'history_row.dart';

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
    final neutral = transaction.isOwnCardTransfer && !inCardHistory;
    final myCard = transaction.myCardLast4Digits;
    final subtitle = switch (date) {
      TransactionTileDate.dateTime => HistoryRow.dateTime(transaction.createdAt),
      TransactionTileDate.time => [
        DateFormatter.time(transaction.createdAt),
        if (myCard != null) CardResponse.mask(myCard),
      ].join(' · '),
      TransactionTileDate.recent => DateFormatter.recent(transaction.createdAt),
      TransactionTileDate.direction => [
        transaction.direction == TransactionDirection.sent ? 'Poslano' : 'Primljeno',
        if (myCard != null) CardResponse.mask(myCard),
      ].join(' · '),
    };

    return HistoryRow(
      title: transaction.title,
      subtitle: subtitle,
      amount: neutral ? transaction.amount : transaction.signedAmount,
      currency: transaction.currencyCode,
      neutral: neutral,
      // Ikona kategorije, a bez nje slika ili inicijali druge strane. Smjer daju boja i predznak (v3 §1)
      avatar: (color) => _avatar(context, color),
      onTap: onTap,
      status: transaction.isCompleted
          ? null
          : StatusLabel(
              label: transaction.transactionStatusName,
              tone: TransactionAppearance.tone(transaction.transactionStatusCode),
            ),
    );
  }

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
    final initials = [
      transaction.counterpartyFirstName,
      transaction.counterpartyLastName,
    ].where((part) => part.isNotEmpty).map((part) => part[0]).join().toUpperCase();
    return PhotoAvatar(
      photoKey: transaction.counterpartyPhotoKey,
      firstName: transaction.counterpartyFirstName,
      lastName: transaction.counterpartyLastName,
      size: AppConstants.transactionRowAvatar,
      // Inicijali su u boji smjera, na krugu koji crta red
      placeholder: Text(initials, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color)),
    );
  }
}
