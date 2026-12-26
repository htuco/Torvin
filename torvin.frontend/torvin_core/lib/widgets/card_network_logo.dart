import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../cards/card_response.dart';

/// Logo mreže za tamnu podlogu kartice: bijeli Visa natpis ili Mastercard krugovi u boji. `height` je visina krugova, a
/// natpis je niži, da oba izgledaju jednako veliko. Mrežu čitaču ekrana kaže kartica na kojoj logo stoji.
class CardNetworkLogo extends StatelessWidget {
  const CardNetworkLogo(this.network, {super.key, required this.height});

  final CardNetwork network;
  final double height;

  /// Udio visine: Visa natpis je skoro četiri puta širi nego što je visok.
  static const double _visaRatio = 0.68;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      widthFactor: 1,
      child: SvgPicture.asset(
        'assets/logo/network_${network.name}.svg',
        package: 'torvin_core',
        height: network == CardNetwork.visa ? height * _visaRatio : height,
        excludeFromSemantics: true,
      ),
    ),
  );
}
