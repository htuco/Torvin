import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';
import 'package:torvin_mobile/features/cards/presentation/receive_code_qr.dart';
import 'package:zxing2/qrcode.dart';

/// Nacrtan kod se čita pravim dekoderom, jer znak u sredini i crveni uglovi odstupaju od običnog QR-a.
void main() {
  // Iste dužine kao kod sa servera: podaci i HMAC potpis u base64url
  const plain = 'torvin:v1:N3x8MTc2MzYzMDEwMA.qJ8sZk3vYw1pR6tLx0Bn5cFhGm2DaKeUoWiVyTzQ4rE';
  const withAmount = 'torvin:v1:MTIzNDV8MTAwMDAwLjAwfDE3NjM2MzAxMDA.qJ8sZk3vYw1pR6tLx0Bn5cFhGm2DaKeUoWiVyTzQ4rE';

  Future<String> decode(ui.Image image) async {
    final bytes = (await image.toByteData())!;
    final pixels = Int32List(image.width * image.height);
    for (var i = 0; i < pixels.length; i++) {
      pixels[i] = 0xFF000000 |
          bytes.getUint8(i * 4) << 16 |
          bytes.getUint8(i * 4 + 1) << 8 |
          bytes.getUint8(i * 4 + 2);
    }
    final source = RGBLuminanceSource(image.width, image.height, pixels);
    return QRCodeReader().decode(BinaryBitmap(HybridBinarizer(source))).text;
  }

  for (final (name, code) in [('bez iznosa', plain), ('s iznosom', withAmount)]) {
    testWidgets('kod $name s ekrana se čita', (tester) async {
      final text = await tester.runAsync(() async {
        // Bijeli rub i tamni panel oko njega, kao u tamnoj temi
        const margin = (AppConstants.qrFrameSize - AppConstants.qrSize) / 2;
        const panel = 40.0;
        const scale = 3.0;
        const side = AppConstants.qrFrameSize + 2 * panel;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..scale(scale)
          ..drawRect(const Rect.fromLTWH(0, 0, side, side), Paint()..color = AppTheme.darkTheme.colorScheme.surface)
          ..translate(panel, panel)
          ..drawRect(
            const Rect.fromLTWH(0, 0, AppConstants.qrFrameSize, AppConstants.qrFrameSize),
            Paint()..color = AppTheme.lightScheme().surfaceContainerLowest,
          )
          ..translate(margin, margin);
        ReceiveCodePainter(code).paint(canvas, const Size.square(AppConstants.qrSize));
        final size = (side * scale).toInt();
        return decode(await recorder.endRecording().toImage(size, size));
      });
      expect(text, code);
    });

    testWidgets('kod $name sa slike za dijeljenje se čita', (tester) async {
      final text = await tester.runAsync(() async {
        final png = await receiveCodeImage(
          code: code,
          cardLabel: 'Glavna •••• 5255',
          validUntil: '19:19',
          amount: code == plain ? null : '100.000,00 BAM',
        );
        final frame = await (await ui.instantiateImageCodec(png)).getNextFrame();
        return decode(frame.image);
      });
      expect(text, code);
    });
  }
}
