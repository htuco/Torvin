import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Pločica kartice 44×30 u boji tipa, a siva kad se kartica ne može koristiti (2d), s logom mreže u sredini.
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
    final skin = CardAppearance.isLocked(card.cardStatusCode) ? CardSkin.blocked : CardAppearance.skin(card.cardTypeId);

    return Container(
      width: AppConstants.cardThumbWidth,
      height: AppConstants.cardThumbHeight,
      decoration: BoxDecoration(
        color: skin.base,
        borderRadius: BorderRadius.circular(AppConstants.radiusGrid),
      ),
      alignment: Alignment.center,
      child: CardNetworkLogo(card.network, height: AppConstants.thumbNetworkLogoHeight),
    );
  }
}
