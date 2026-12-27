import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

/// Pravi font, za provjere širine: testni ima kvadratne znakove i puno je širi od Intera. Učitavanje ide van lažnog
/// vremena testa, da obavijest o novom fontu stigne prije prvog crtanja.
Future<void> loadInter(WidgetTester tester) async {
  await tester.runAsync(() {
    final inter = FontLoader(AppTheme.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('../torvin_core/assets/fonts/Inter-$weight.ttf').readAsBytesSync();
      inter.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    return inter.load();
  });
  await tester.pump();
}
