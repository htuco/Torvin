import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

/// Testovi admina crtaju tekst pravim fontom (Inter), a ne testnim fontom u kojem je svaki znak kvadrat. Tabela i
/// panel detalja na najužem prozoru (1280) imaju tijesne kolone, pa provjera prelivanja ima smisla samo sa
/// stvarnim širinama teksta.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final inter = FontLoader(AppTheme.fontFamily);
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(rootBundle.load('packages/torvin_core/assets/fonts/Inter-$weight.ttf'));
  }
  await inter.load();
  await testMain();
}
