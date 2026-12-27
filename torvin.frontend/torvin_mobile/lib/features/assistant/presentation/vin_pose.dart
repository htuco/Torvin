import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;

/// Šta Vin radi. `hello` i `answering` traju kratko, pa prelaze u mirovanje.
enum VinState { hello, idle, thinking, answering, error }

enum VinEyes { open, happy, flat }

/// Pomak i zaokret (stepeni) jednog dijela, u koordinatama slike 1254×1254.
typedef VinPart = ({Offset offset, double angle});

const VinPart _still = (offset: Offset.zero, angle: 0);

/// Položaj svih dijelova u trenutku `seconds` od ulaska u stanje. Vrijednosti su iz demoa animacije.
class VinPose {
  const VinPose({
    this.body = _still,
    this.head = _still,
    this.leftArm = _still,
    this.rightArm = _still,
    this.leftEar = _still,
    this.rightEar = _still,
    this.eyes = VinEyes.open,
    this.eyesOffset = Offset.zero,
    this.eyesOpen = 1,
    this.glow = 0.15,
  });

  final VinPart body;
  final VinPart head;
  final VinPart leftArm;
  final VinPart rightArm;
  final VinPart leftEar;
  final VinPart rightEar;
  final VinEyes eyes;
  final Offset eyesOffset;

  /// Visina otvorenog oka: 1 je otvoreno, a treptaj je blizu 0.
  final double eyesOpen;

  /// Jačina sjaja na grudima, od 0 do 1.
  final double glow;

  static const double helloSeconds = 2.8;
  static const double answeringSeconds = 2;

  /// Koliko traje prijelaz iz jedne poze u drugu.
  static const double blendSeconds = 0.5;

  /// `from` je poza u kojoj je Vin bio kad je stanje promijenjeno: nova se iz nje dobija postepeno.
  static VinPose of(VinState state, double seconds, {VinPose? from}) {
    final t = seconds;
    final pose = switch (state) {
      VinState.hello => _thenIdle(_hello, t, helloSeconds),
      VinState.answering => _thenIdle(_answering, t, answeringSeconds),
      VinState.thinking => _thinking(t),
      VinState.error => _error(t),
      VinState.idle => _idle(t),
    };
    return from == null || t >= blendSeconds ? pose : lerp(from, pose, Curves.easeInOut.transform(t / blendSeconds));
  }

  /// Kratko stanje zadnjih `blendSeconds` prelazi u mirovanje, da na kraju nema skoka.
  static VinPose _thenIdle(VinPose Function(double t) pose, double t, double end) {
    final into = (t - (end - blendSeconds)) / blendSeconds;
    if (into <= 0) {
      return pose(t);
    }
    return into >= 1 ? _idle(t) : lerp(pose(t), _idle(t), Curves.easeInOut.transform(into));
  }

  /// Poza između `a` (x = 0) i `b` (x = 1). Oblik oka se ne može pretapati, pa se oči zatvore i otvore u novom.
  static VinPose lerp(VinPose a, VinPose b, double x) {
    VinPart part(VinPart from, VinPart to) =>
        (offset: Offset.lerp(from.offset, to.offset, x)!, angle: from.angle + (to.angle - from.angle) * x);
    final sameEyes = a.eyes == b.eyes;
    return VinPose(
      body: part(a.body, b.body),
      head: part(a.head, b.head),
      leftArm: part(a.leftArm, b.leftArm),
      rightArm: part(a.rightArm, b.rightArm),
      leftEar: part(a.leftEar, b.leftEar),
      rightEar: part(a.rightEar, b.rightEar),
      eyes: x < .5 ? a.eyes : b.eyes,
      eyesOffset: Offset.lerp(a.eyesOffset, b.eyesOffset, x)!,
      eyesOpen: sameEyes
          ? a.eyesOpen + (b.eyesOpen - a.eyesOpen) * x
          : x < .5
              ? a.eyesOpen * (1 - 2 * x)
              : b.eyesOpen * (2 * x - 1),
      glow: a.glow + (b.glow - a.glow) * x,
    );
  }

  static VinPose _idle(double t) {
    final w = _wave(t, 3.6);
    return VinPose(
      body: _float(t),
      head: (
        offset: Offset(0, _track(t, 3.6, const [(0, 0), (.3, -10), (.7, 4), (1, 0)])),
        angle: _track(t, 3.6, const [(0, 0), (.3, -3), (.7, 2), (1, 0)]),
      ),
      leftArm: (offset: Offset(0, 12 * w), angle: -7 * w),
      rightArm: (offset: Offset(0, 12 * w), angle: 7 * w),
      leftEar: (offset: Offset.zero, angle: _twitch(t)),
      rightEar: (offset: Offset.zero, angle: -_twitch(t)),
      eyesOpen: _blink(t),
      glow: 0.15 + 0.4 * w,
    );
  }

  static VinPose _hello(double t) => VinPose(
        body: _float(t),
        head: (offset: Offset.zero, angle: 7 * _wave(t, 2.8)),
        rightArm: (
          offset: Offset(20, _track(t, 1.4, const [(0, -150), (.25, -160), (.5, -150), (.75, -160), (1, -150)])),
          angle: _track(t, 1.4, const [(0, -38), (.25, -68), (.5, -36), (.75, -68), (1, -38)]),
        ),
        eyes: VinEyes.happy,
        glow: 0.15 + 0.4 * _wave(t, 3.6),
      );

  static VinPose _thinking(double t) {
    final think = _wave(t, 2.6);
    final tilt = _wave(t, 2.4);
    return VinPose(
      body: (offset: Offset(0, -12 * tilt), angle: -5 + 10 * tilt),
      head: (offset: Offset.zero, angle: -9 + 18 * think),
      // Desna ruka ide prema bradi
      rightArm: (offset: Offset(-20, -55 - 20 * think), angle: -28 - 8 * think),
      eyesOffset: Offset(_track(t, 1.6, const [(0, -45), (.45, 45), (.55, 45), (1, -45)]), -14),
      glow: 0.15 + 0.4 * _wave(t, 0.8),
    );
  }

  static VinPose _answering(double t) => VinPose(
        body: (offset: Offset(0, _track(t, 1, const [(0, 0), (.3, -44), (.6, 4), (1, 0)])), angle: 0),
        head: (
          offset: Offset(0, _track(t, 1, const [(0, 0), (.3, -18), (.65, 0), (1, 0)])),
          angle: _track(t, 1, const [(0, 0), (.3, -4), (.65, 4), (1, 0)]),
        ),
        leftArm: (
          offset: Offset(0, _track(t, 1, const [(0, 0), (.4, -30), (1, 0)])),
          angle: _track(t, 1, const [(0, 0), (.4, 24), (1, 0)]),
        ),
        rightArm: (
          offset: Offset(0, _track(t, 1, const [(0, 0), (.6, -30), (1, 0)])),
          angle: _track(t, 1, const [(0, 0), (.6, -24), (1, 0)]),
        ),
        eyes: VinEyes.happy,
        glow: 0.15 + 0.4 * _wave(t, 1),
      );

  static VinPose _error(double t) => VinPose(
        head: (
          offset: Offset.zero,
          angle: _track(t, 1.8, const [(0, 0), (.08, -9), (.17, 9), (.26, -9), (.35, 9), (.45, 0), (1, 0)]),
        ),
        leftArm: (offset: const Offset(0, 30), angle: -28),
        rightArm: (offset: const Offset(0, 30), angle: 28),
        leftEar: (offset: Offset.zero, angle: -28),
        rightEar: (offset: Offset.zero, angle: 28),
        eyes: VinEyes.flat,
        glow: 0.05,
      );

  static VinPart _float(double t) => (offset: Offset(0, -28 * _wave(t, 3.6)), angle: 0);

  static double _twitch(double t) =>
      _track(t, 4.8, const [(0, 0), (.7, 0), (.74, -14), (.78, 5), (.82, 0), (1, 0)]);

  static double _blink(double t) => _track(t, 4.2, const [(0, 1), (.92, 1), (.95, .08), (1, 1)]);

  /// Glatko 0 → 1 → 0 u jednom periodu.
  static double _wave(double t, double period) => (1 - math.cos(2 * math.pi * t / period)) / 2;

  /// Vrijednost između ključnih tačaka (udio perioda, vrijednost), kao CSS `@keyframes`.
  static double _track(double t, double period, List<(double, double)> keys) {
    final at = (t / period) % 1;
    for (var i = 1; i < keys.length; i++) {
      final (end, to) = keys[i];
      if (at <= end) {
        final (start, from) = keys[i - 1];
        return from + (to - from) * Curves.easeInOut.transform((at - start) / (end - start));
      }
    }
    return keys.last.$2;
  }
}
