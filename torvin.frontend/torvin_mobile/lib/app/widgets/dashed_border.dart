import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Isprekidana ivica zaobljenog pravougaonika (1d, 1i). Flutter `Border` nema isprekidanu liniju, pa se crtice režu s
/// putanje ivice: crtica i razmak iste dužine. Crta se preko kartice (`foregroundPainter`), jer bi je pozadina inače
/// prekrila.
class DashedBorder extends CustomPainter {
  const DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = AppConstants.dashedBorderWidth / 2;
    final border = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(inset, inset, size.width - 2 * inset, size.height - 2 * inset),
        const Radius.circular(AppConstants.radiusCard),
      ));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppConstants.dashedBorderWidth;

    for (final PathMetric metric in border.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 2 * AppConstants.dashLength) {
        canvas.drawPath(metric.extractPath(start, start + AppConstants.dashLength), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorder oldDelegate) => oldDelegate.color != color;
}
