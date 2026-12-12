import 'package:flutter/widgets.dart';
import 'package:torvin_core/torvin_core.dart';

/// Master-details iz dizajna admina (2d): lista lijevo, a detalji odabranog zapisa desno u panelu širine 432. Bez
/// odabira lista zauzima cijelu širinu (2e), pa admin ostaje u kontekstu liste dok pregleda više zapisa.
class MasterDetailLayout extends StatelessWidget {
  const MasterDetailLayout({super.key, required this.master, this.detail});

  final Widget master;

  /// Panel detalja; `null` kad ništa nije odabrano.
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    if (detail == null) {
      return master;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: master),
        const SizedBox(width: AppConstants.spacingMD),
        SizedBox(width: AppConstants.detailsPanelWidth, child: detail),
      ],
    );
  }
}
