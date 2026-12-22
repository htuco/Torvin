import 'package:flutter/material.dart';
import 'package:torvin_core/torvin_core.dart';

/// Pločica kartice 44×30 u boji tipa, a siva kad se kartica ne može koristiti (2d).
class CardThumb extends StatelessWidget {
  const CardThumb({super.key, required this.card});

  final CardResponse card;

  /// Mreža kako je piše 2d: "VISA" velikim slovima, a "Mastercard" kao naziv.
  static String networkLabel(CardNetwork network) => switch (network) {
    CardNetwork.visa => 'VISA',
    CardNetwork.mastercard => 'Mastercard',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.torvinColors;

    return Container(
      width: AppConstants.cardThumbWidth,
      height: AppConstants.cardThumbHeight,
      decoration: BoxDecoration(
        color: CardAppearance.isLocked(card.cardStatusCode)
            ? colors.cardBlocked
            : CardAppearance.color(colors, card.cardTypeId),
        borderRadius: BorderRadius.circular(AppConstants.radiusGrid),
      ),
    );
  }
}
