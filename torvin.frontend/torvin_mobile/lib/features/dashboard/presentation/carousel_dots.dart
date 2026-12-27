import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Tačke ispod karusela (1b): aktivna je duža i primarne boje.
class CarouselDots extends StatelessWidget {
  const CarouselDots({super.key, required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inactive = context.torvinColors.carouselDot;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: AppConstants.carouselDotGap),
          Container(
            width: i == current ? AppConstants.carouselDotActiveWidth : AppConstants.carouselDotSize,
            height: AppConstants.carouselDotSize,
            decoration: BoxDecoration(
              color: i == current ? scheme.primary : inactive,
              borderRadius: BorderRadius.circular(AppConstants.radiusFull),
            ),
          ),
        ],
      ],
    );
  }
}
