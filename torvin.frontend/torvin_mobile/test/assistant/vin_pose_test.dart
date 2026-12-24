import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_mobile/features/assistant/presentation/vin_pose.dart';

void main() {
  test('svako stanje ima svoj izraz u mirnoj pozi', () {
    expect(VinPose.of(VinState.idle, 0).eyes, VinEyes.open);
    expect(VinPose.of(VinState.hello, 0).eyes, VinEyes.happy);
    expect(VinPose.of(VinState.answering, 0).eyes, VinEyes.happy);
    expect(VinPose.of(VinState.error, 0).eyes, VinEyes.flat);
    expect(VinPose.of(VinState.thinking, 0).eyesOffset.dx, -45);
    expect(VinPose.of(VinState.hello, 0).rightArm.angle, -38);
  });

  test('pozdrav i odgovaranje poslije kratkog vremena prelaze u mirovanje', () {
    expect(VinPose.of(VinState.hello, VinPose.helloSeconds).eyes, VinEyes.open);
    expect(VinPose.of(VinState.answering, VinPose.answeringSeconds).eyes, VinEyes.open);
    expect(VinPose.of(VinState.error, 60).eyes, VinEyes.flat);
  });

  test('prijelaz iz pozdrava u mirovanje nema skoka', () {
    var previous = VinPose.of(VinState.hello, 0);
    for (var t = 1 / 60; t < VinPose.helloSeconds + 0.5; t += 1 / 60) {
      final pose = VinPose.of(VinState.hello, t);
      expect((pose.rightArm.offset - previous.rightArm.offset).distance, lessThan(12), reason: 't=$t');
      expect((pose.rightArm.angle - previous.rightArm.angle).abs(), lessThan(8), reason: 't=$t');
      previous = pose;
    }
  });

  test('novo stanje kreće iz zatečene poze, a oči mijenjaju oblik zatvorene', () {
    final from = VinPose.of(VinState.thinking, 1);

    expect(VinPose.of(VinState.answering, 0, from: from).head.angle, from.head.angle);
    final middle = VinPose.of(VinState.answering, VinPose.blendSeconds / 2, from: from);
    expect(middle.eyesOpen, closeTo(0, 0.01));
  });

  test('mirovanje se vrti bez skoka, i kad se krugovi različitih dijelova ne poklapaju', () {
    var previous = VinPose.of(VinState.idle, 0);
    for (var t = 1 / 60; t < 30; t += 1 / 60) {
      final pose = VinPose.of(VinState.idle, t);
      for (final (a, b) in [
        (previous.body, pose.body),
        (previous.head, pose.head),
        (previous.leftArm, pose.leftArm),
        (previous.leftEar, pose.leftEar),
      ]) {
        expect((b.offset - a.offset).distance, lessThan(3), reason: 't=$t');
        expect((b.angle - a.angle).abs(), lessThan(4), reason: 't=$t');
      }
      expect((pose.eyesOpen - previous.eyesOpen).abs(), lessThan(0.3), reason: 't=$t');
      previous = pose;
    }
  });

  test('u mirovanju lebdi i trepne', () {
    expect(VinPose.of(VinState.idle, 1.8).body.offset.dy, closeTo(-28, 0.01));
    expect(VinPose.of(VinState.idle, 4.2 * 0.95).eyesOpen, closeTo(0.08, 0.01));
  });
}
