import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vin_pose.dart';

/// Slika Vina bez očiju, dekodirana jednom i na manju širinu od originala.
final vinImageProvider = FutureProvider<ui.Image>((ref) async {
  final data = await rootBundle.load('assets/images/vin.png');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 720);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  return image;
});

/// Animirani Vin. Uz smanjeno kretanje stoji u mirnoj pozi svog stanja.
class VinAvatar extends ConsumerStatefulWidget {
  const VinAvatar({super.key, required this.state, required this.size, this.look, this.headOnly = false});

  final VinState state;
  final double size;

  /// Samo glava, kao ikona na Početnoj.
  final bool headOnly;

  /// Kuda Vin gleda, od -1 do 1 po obje ose (prst na praznom ekranu).
  final ValueNotifier<Offset>? look;

  @override
  ConsumerState<VinAvatar> createState() => _VinAvatarState();
}

class _VinAvatarState extends ConsumerState<VinAvatar> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker = createTicker((elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6);

  /// Poza iz prethodnog stanja, iz koje se prelazi u novo.
  VinPose? _from;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VinAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Novo stanje počinje od svog prvog kadra
    if (oldWidget.state != widget.state) {
      _from = VinPose.of(oldWidget.state, _seconds.value, from: _from);
      _ticker.stop();
      _seconds.value = 0;
      _sync();
    }
  }

  void _sync() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      _seconds.value = 0;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = ref.watch(vinImageProvider).value;
    return Semantics(
      label: 'Vin',
      image: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: image == null
              ? null
              : _VinPainter(
                  image: image,
                  state: widget.state,
                  seconds: _seconds,
                  from: MediaQuery.disableAnimationsOf(context) ? null : _from,
                  look: MediaQuery.disableAnimationsOf(context) ? null : widget.look,
                  headOnly: widget.headOnly,
                ),
        ),
      ),
    );
  }
}

/// Mirna glava uz poruku.
class VinHead extends ConsumerWidget {
  const VinHead({super.key});

  static const double size = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(vinImageProvider).value;
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size.square(size),
        painter: image == null ? null : _VinPainter(image: image, headOnly: true),
      ),
    );
  }
}

/// Slika se reže na dijelove po poligonima, a oči i sjaj se crtaju kodom.
class _VinPainter extends CustomPainter {
  _VinPainter({
    required this.image,
    this.state = VinState.idle,
    this.seconds,
    this.from,
    this.look,
    this.headOnly = false,
  }) : super(repaint: Listenable.merge([seconds, look]));

  final ui.Image image;
  final VinState state;
  final ValueNotifier<double>? seconds;
  final VinPose? from;
  final ValueNotifier<Offset>? look;
  final bool headOnly;

  static const double _side = 1254;

  // Boje crteža, ne teme: iste su u obje teme, kao i sama slika
  static const Color _eye = Color(0xFFFF2A1F);
  static const Color _glow = Color(0xFFFF4A3D);

  static final Path _leftEar = _polygon([255, 135, 345, 135, 378, 240, 370, 338, 322, 348, 268, 250]);
  static final Path _rightEar = _polygon([950, 322, 962, 240, 1010, 140, 1100, 125, 1096, 195, 1035, 300, 990, 338]);
  static final Path _head = _polygon([
    200, 100, 255, 135, 268, 250, 322, 348, 370, 338, 378, 240, 345, 135, 950, 135, 962, 240, 950, 322, 990, 338, //
    1035, 300, 1096, 195, 1150, 200, 1150, 606, 1000, 606, 940, 636, 757, 638, 720, 641, 655, 642.5, 590, 641, //
    555, 638, 360, 636, 330, 590, 200, 590,
  ]);
  static final Path _leftArm = _polygon([40, 590, 330, 590, 420, 700, 428, 742, 385, 790, 270, 835, 40, 780]);
  static final Path _rightArm = _polygon([906, 662, 1254, 662, 1254, 935, 988, 935, 962, 862, 908, 778]);
  // Gornji rub je zaobljen ispod vrata, koji se ne crta, pa glava lebdi
  static final Path _torso = _polygon([
    390, 652, 545, 652, 575, 653, 590, 651, 620, 649, 655, 648.5, 700, 649, 735, 651, 760, 654, 790, 654, //
    906, 652, 906, 778, 962, 862, 962, 1170, 375, 1170, 375, 800, 385, 790, 428, 742, 420, 700,
  ]);

  static Path _polygon(List<double> xy) => Path()
    ..addPolygon([for (var i = 0; i < xy.length; i += 2) Offset(xy[i], xy[i + 1])], true);

  @override
  void paint(Canvas canvas, Size size) {
    final pose = VinPose.of(state, seconds?.value ?? 0, from: from);
    final gaze = look?.value ?? Offset.zero;

    if (headOnly) {
      // Kvadrat oko glave s antenama
      canvas.scale(size.width / 960);
      canvas.translate(-195, 110);
      _part(canvas, pose.head, const Offset(650, 645), Offset.zero, () => _drawHead(canvas, pose, Offset.zero));
      return;
    }

    canvas.scale(size.width / _side);
    _part(canvas, pose.body, const Offset(627, 640), Offset.zero, () {
      _part(canvas, pose.leftArm, const Offset(395, 740), gaze * 22, () => _clip(canvas, _leftArm));
      _part(canvas, pose.rightArm, const Offset(925, 750), gaze * 22, () => _clip(canvas, _rightArm));
      _part(canvas, _noPart, Offset.zero, gaze * 8, () {
        _clip(canvas, _torso);
        _drawGlow(canvas, const Offset(622, 790), 135 + 30 * pose.glow, pose.glow);
      });
      _part(canvas, pose.head, const Offset(650, 645), gaze * 28, () => _drawHead(canvas, pose, gaze * 26));
    });
  }

  static const VinPart _noPart = (offset: Offset.zero, angle: 0);

  void _part(Canvas canvas, VinPart part, Offset pivot, Offset shift, VoidCallback draw) {
    final target = pivot + part.offset + shift;
    canvas.save();
    canvas.translate(target.dx, target.dy);
    canvas.rotate(part.angle * math.pi / 180);
    canvas.translate(-pivot.dx, -pivot.dy);
    draw();
    canvas.restore();
  }

  void _clip(Canvas canvas, Path path) {
    canvas.save();
    canvas.clipPath(path);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      const Rect.fromLTWH(0, 0, _side, _side),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  void _drawHead(Canvas canvas, VinPose pose, Offset gaze) {
    _part(canvas, pose.leftEar, const Offset(335, 330), Offset.zero, () => _clip(canvas, _leftEar));
    _part(canvas, pose.rightEar, const Offset(975, 315), Offset.zero, () => _clip(canvas, _rightEar));
    _clip(canvas, _head);

    canvas.save();
    final offset = pose.eyesOffset + gaze;
    canvas.translate(offset.dx, offset.dy);
    // Treptaj i promjena oblika skupljaju oči po visini, oko njihove sredine
    canvas.translate(0, 404);
    canvas.scale(1, pose.eyesOpen);
    canvas.translate(0, -404);
    // Prvo zamućeni sloj kao sjaj, pa oštre oči preko njega
    for (final blur in const [MaskFilter.blur(BlurStyle.normal, 12), null]) {
      _drawEyes(canvas, pose, blur);
    }
    canvas.restore();
  }

  void _drawEyes(Canvas canvas, VinPose pose, MaskFilter? blur) {
    final fill = Paint()
      ..color = _eye
      ..maskFilter = blur;
    switch (pose.eyes) {
      case VinEyes.open:
        for (final x in const [516.0, 680.0]) {
          final rect = Rect.fromCenter(center: Offset(x, 404), width: 76, height: 132);
          canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(38)), fill);
        }
      case VinEyes.happy:
        final stroke = Paint()
          ..color = _eye
          ..maskFilter = blur
          ..style = PaintingStyle.stroke
          ..strokeWidth = 30
          ..strokeCap = StrokeCap.round;
        for (final x in const [472.0, 636.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 428)
              ..quadraticBezierTo(x + 44, 362, x + 88, 428),
            stroke,
          );
        }
      case VinEyes.flat:
        for (final x in const [470.0, 634.0]) {
          final rect = Rect.fromLTWH(x, 392, 92, 26);
          canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(13)), fill);
        }
    }
  }

  void _drawGlow(Canvas canvas, Offset center, double radius, double strength) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [_glow.withValues(alpha: strength), _glow.withValues(alpha: 0)],
        ),
    );
  }

  @override
  bool shouldRepaint(_VinPainter old) => old.image != image || old.state != state || old.headOnly != headOnly;
}
