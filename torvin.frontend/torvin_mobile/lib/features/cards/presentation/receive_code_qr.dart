import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:torvin_core/torvin_core.dart';

/// QR kod za primanje: zaobljeni moduli, crvene sredine uglova i znak Torvin u sredini. Znak prekrije dio koda, pa je
/// nivo korekcije greške najviši (H). Boje su uvijek svijetle teme, jer skener traži tamne module na svijetloj podlozi.
class ReceiveCodePainter extends CustomPainter {
  ReceiveCodePainter(this.data)
    : _qr = QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.H));

  final String data;
  final QrImage _qr;

  /// Ugao koda je uvijek 7×7 modula.
  static const int _eye = 7;

  /// Dio širine koda koji zauzme kvadrat sa znakom.
  static const double _markShare = 0.24;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = AppTheme.lightScheme();
    final count = _qr.moduleCount;
    final module = size.width / count;
    final dark = Paint()..color = colors.onSurface;
    final light = Paint()..color = colors.surfaceContainerLowest;
    final red = Paint()..color = colors.primary;
    RRect rounded(Rect rect, double radius) => RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // Neparan broj modula, da kvadrat stoji tačno na mreži
    final markModules = (count * _markShare / 2).floor() * 2 + 1;
    final markStart = (count - markModules) ~/ 2;
    bool underMark(int i) => i >= markStart && i < markStart + markModules;
    bool inEye(int row, int column) =>
        (row < _eye && (column < _eye || column >= count - _eye)) || (row >= count - _eye && column < _eye);

    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (!_qr.isDark(row, column) || inEye(row, column) || (underMark(row) && underMark(column))) {
          continue;
        }
        final rect = Rect.fromLTWH(column * module, row * module, module, module).deflate(module * 0.04);
        canvas.drawRRect(rounded(rect, module * 0.35), dark);
      }
    }

    for (final (row, column) in [(0, 0), (0, count - _eye), (count - _eye, 0)]) {
      final eye = Rect.fromLTWH(column * module, row * module, _eye * module, _eye * module);
      canvas
        ..drawRRect(rounded(eye, module * 2), dark)
        ..drawRRect(rounded(eye.deflate(module), module * 1.3), light)
        ..drawRRect(rounded(eye.deflate(module * 2), module * 0.8), red);
    }

    final mark = Rect.fromLTWH(
      markStart * module,
      markStart * module,
      markModules * module,
      markModules * module,
    ).deflate(module * 0.25);
    final markBox = rounded(mark, mark.width * 0.2);
    canvas
      ..drawRRect(markBox, light)
      ..drawRRect(
        markBox,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = module * 0.2
          ..color = colors.outline,
      )
      ..save()
      ..translate(mark.left + mark.width * 0.22, mark.top + mark.height * 0.22);
    TorvinMarkPainter(colors.primary).paint(canvas, mark.size * 0.56);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ReceiveCodePainter oldDelegate) => oldDelegate.data != data;
}

/// Slika koda za dijeljenje, s karticom, iznosom i rokom, jer kod kratko važi.
Future<Uint8List> receiveCodeImage({
  required String code,
  required String cardLabel,
  required String validUntil,
  String? amount,
}) async {
  const width = 1080.0;
  const height = 1440.0;
  const qr = 780.0;
  final colors = AppTheme.lightScheme();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, width, height), Paint()..color = colors.surfaceContainerLowest);

  void line(String text, double top, double size, {FontWeight weight = FontWeight.w400, Color? color}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: size,
          fontWeight: weight,
          color: color ?? colors.onSurface,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(minWidth: width - 160, maxWidth: width - 160);
    painter
      ..paint(canvas, Offset(80, top))
      ..dispose();
  }

  line(cardLabel, 90, 52, weight: FontWeight.w600);
  if (amount != null) {
    line('Traži se $amount', 170, 44, weight: FontWeight.w600, color: colors.primary);
  }
  canvas
    ..save()
    ..translate((width - qr) / 2, 290);
  ReceiveCodePainter(code).paint(canvas, const Size.square(qr));
  canvas.restore();
  line('Važi do $validUntil', 1150, 44, weight: FontWeight.w600);
  line('Skenirajte kod u aplikaciji Torvin.', 1220, 36, color: colors.onSurfaceVariant);

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  picture.dispose();
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
