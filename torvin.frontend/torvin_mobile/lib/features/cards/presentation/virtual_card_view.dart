import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Kartica iz odgovora API-ja: lice `TorvinCard`, a ispod njega naziv, status i balans.
class VirtualCardView extends StatelessWidget {
  const VirtualCardView({
    super.key,
    required this.card,
    this.showName = false,
    this.hideBalance = false,
  });

  final CardResponse card;

  /// U karuselu se uz tip piše i naziv kartice, jer se kartice razlikuju po njemu.
  final bool showName;

  /// Balans bez cifara, kad korisnik na Početnoj sakrije iznose.
  final bool hideBalance;

  /// Lice kartice iz odgovora API-ja.
  static Widget face(CardResponse card, {bool digitsOnTop = false}) => TorvinCard(
    last4Digits: card.last4Digits,
    holderName: card.holderName,
    expiresAt: card.expiresAt,
    skin: CardAppearance.skin(card.cardTypeId),
    typeName: card.cardTypeName,
    currency: card.currencyCode,
    network: card.network,
    blockedLabel: CardAppearance.isLocked(card.cardStatusCode) ? card.cardStatusName : null,
    digitsOnTop: digitsOnTop,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = card.name;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        face(card),
        const SizedBox(height: AppConstants.spacingRow),
        // Wrap prelama red na uskom ekranu umjesto da naziv, status i balans izađu preko ivice
        Wrap(
          spacing: AppConstants.spacingSM,
          runSpacing: AppConstants.spacingSM,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              showName && name != null ? '$name · ${card.cardTypeName}' : card.cardTypeName,
              style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            StatusChip(label: card.cardStatusName, tone: CardAppearance.tone(card.cardStatusCode)),
            MoneyText(card.balance, currency: card.currencyCode, hidden: hideBalance),
          ],
        ),
      ],
    );
  }
}
