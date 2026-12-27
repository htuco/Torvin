import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Horizontalni logotip: tamni natpis na svijetloj temi, svijetli na tamnoj. Znak je u obje crven.
class TorvinLogo extends StatelessWidget {
  const TorvinLogo({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final variant = Theme.of(context).brightness == Brightness.dark ? 'red_on_dark' : 'dark';
    return SvgPicture.asset(
      'assets/logo/torvin_logo_$variant.svg',
      package: 'torvin_core',
      height: height,
      semanticsLabel: 'Torvin',
    );
  }
}

/// Bijeli znak "T" za crvenu ili tamnu podlogu. Dekoracija je, jer ime uvijek stoji uz njega.
class TorvinMark extends StatelessWidget {
  const TorvinMark({super.key, required this.height, this.color});

  final double height;

  /// Bez boje je znak bijel.
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/logo/torvin_mark_white.svg',
        package: 'torvin_core',
        height: height,
        colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
        excludeFromSemantics: true,
      );
}
