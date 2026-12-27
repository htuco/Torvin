import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Traka napretka iz 1b (kartice Štednja i Budžet): visina 8, zaobljenje 4, podloga `surfaceContainerHigh`, a punjenje
/// u boji stanja. Procenat iznad 100 (prekoračen budžet) puni cijelu traku.
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.percent, required this.color});

  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(AppConstants.progressBarRadius));
    return Container(
      height: AppConstants.progressBarHeight,
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHigh, borderRadius: radius),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: percent.clamp(0, 100) / 100,
        child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: radius)),
      ),
    );
  }
}
