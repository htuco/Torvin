import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Testovi rade s uključenim "manje pokreta": hero auth ekrana se inače stalno pomjera, pa `pumpAndSettle` ne bi
/// završio. Test koji provjerava animaciju vraća vrijednost sam.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    binding.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  });
  await testMain();
}
