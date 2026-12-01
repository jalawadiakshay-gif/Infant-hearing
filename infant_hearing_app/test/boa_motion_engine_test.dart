import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/features/boa/domain/boa_models.dart';
import 'package:infant_hearing_app/features/boa/presentation/controllers/boa_controller.dart';
import 'package:infant_hearing_app/features/boa/services/motion/boa_motion_engine.dart';

/// Synthetic 64×48 "camera" with a fixed textured scene (cot + infant),
/// sensor noise, and optional infant movement / camera artefacts.
class _Scene {
  static const w = 64, h = 48, pad = 8;
  final _rng = Random(42);
  late final List<int> _texture; // (w+2pad) × (h+2pad)

  _Scene() {
    const tw = w + 2 * pad, th = h + 2 * pad;
    // Smooth texture: sum of a few sinusoids + mild randomness.
    _texture = List<int>.generate(tw * th, (i) {
      final x = i % tw, y = i ~/ tw;
      final v = 120 + 40 * sin(x / 3.1) + 30 * cos(y / 2.7) + 15 * sin((x + y) / 1.9);
      return v.round().clamp(0, 255);
    });
  }

  LumaFrame frame(int tMs, {
    int camDx = 0,
    int camDy = 0,
    int exposure = 0,
    List<Rectangle<int>> blobs = const [],
  }) {
    const tw = w + 2 * pad;
    final px = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var v = _texture[(y + pad + camDy) * tw + (x + pad + camDx)];
        for (final b in blobs) {
          if (b.containsPoint(Point(x, y))) v = 235;
        }
        v += exposure + _rng.nextInt(5) - 2; // ±2 sensor noise
        px[y * w + x] = v.clamp(0, 255);
      }
    }
    return LumaFrame(w, h, px, tMs);
  }
}

const _dt = 66; // ~15 fps
const _onset = 4000;

/// Runs frames from t=0 to onset+5.5 s with [build] choosing each frame.
BoaTrialAnalysis _run(LumaFrame Function(_Scene s, int t) build,
    {bool Function(int t)? deviceMoving, int postMs = 2000}) {
  final scene = _Scene();
  final engine = BoaMotionEngine();
  for (var t = 0; t <= _onset + 5500; t += _dt) {
    engine.process(build(scene, t), deviceMoving: deviceMoving?.call(t) ?? false);
  }
  return engine.analyzeTrial(onsetMs: _onset, postMs: postMs);
}

/// An arm sweeping sideways between [from] and [to] ms after onset.
LumaFrame Function(_Scene s, int t) _armMovesBetween(int from, int to) => (s, t) {
      final dt = t - _onset;
      if (dt >= from && dt < to) {
        final x = 20 + ((dt - from) ~/ _dt) * 2;
        return s.frame(t, blobs: [Rectangle(x, 22, 8, 6)]);
      }
      return s.frame(t);
    };

void main() {
  test('still infant → no response', () {
    final a = _run((s, t) => s.frame(t));
    expect(a.verdict, BoaAiVerdict.noResponse);
    expect(a.trace, hasLength(40));
  });

  test('limb movement 600 ms after onset → response with correct latency', () {
    final a = _run((s, t) {
      final dt = t - _onset;
      if (dt >= 600 && dt < 1300) {
        final x = 20 + ((dt - 600) ~/ _dt) * 2; // arm sweeping sideways
        return s.frame(t, blobs: [Rectangle(x, 22, 8, 6)]);
      }
      return s.frame(t);
    });
    expect(a.verdict, BoaAiVerdict.response);
    expect(a.responseType, BoaResponseType.bodyMovement);
    expect(a.latencyMs, inInclusiveRange(550, 800));
    expect(a.confidence, greaterThan(0.5));
  });

  test('whole-body startle → startle response', () {
    // Infant body occupies most of the guide throughout; at 300 ms the whole
    // body jerks and both arms fling out (Moro-like).
    final a = _run((s, t) {
      final dt = t - _onset;
      if (dt >= 300 && dt < 900) {
        final k = (dt - 300) ~/ _dt;
        final j = k.isEven ? 4 : -4;
        return s.frame(t, blobs: [
          Rectangle(18 + j, 12 + j ~/ 2, 28, 22), // trunk jerking
          Rectangle(6, 14 + (k % 3) * 3, 12, 5),  // left arm out
          Rectangle(46, 14 + (k % 3) * 3, 12, 5), // right arm out
        ]);
      }
      return s.frame(t, blobs: [const Rectangle(18, 12, 28, 22)]);
    });
    expect(a.verdict, BoaAiVerdict.response);
    expect(a.responseType, BoaResponseType.startle);
  });

  test('small hand tremor (1 px camera shifts) is compensated → no response', () {
    final a = _run((s, t) {
      final k = t ~/ _dt;
      return s.frame(t, camDx: k.isEven ? 0 : 1, camDy: k % 3 == 0 ? 1 : 0);
    });
    expect(a.verdict, BoaAiVerdict.noResponse);
  });

  test('phone moved during trial → inconclusive, never a false response', () {
    final a = _run((s, t) {
      final dt = t - _onset;
      if (dt > 0 && dt < 5000) {
        final k = t ~/ _dt;
        return s.frame(t, camDx: k.isEven ? -3 : 3);
      }
      return s.frame(t);
    });
    expect(a.verdict, BoaAiVerdict.inconclusive);
  });

  test('camera jump larger than the shift search is never a response', () {
    // 7 px between frames cannot be matched by the ±3 px search; the
    // unexplained change of the background ring must mark the frames as
    // camera motion (it used to look like a large infant movement).
    final shaking = _run((s, t) {
      final dt = t - _onset;
      if (dt > 300 && dt < 2500) return s.frame(t, camDx: (t ~/ _dt).isEven ? 0 : 7);
      return s.frame(t);
    });
    expect(shaking.verdict, isNot(BoaAiVerdict.response));
    final bumped = _run((s, t) => s.frame(t, camDx: t - _onset > 800 ? 7 : 0));
    expect(bumped.verdict, isNot(BoaAiVerdict.response));
  });

  test('gyroscope-reported shake → inconclusive', () {
    final a = _run(
      (s, t) => s.frame(t),
      deviceMoving: (t) => t > _onset && t < _onset + 4500,
    );
    expect(a.verdict, BoaAiVerdict.inconclusive);
  });

  test('auto-exposure change at onset is not a response', () {
    final a = _run((s, t) => s.frame(t, exposure: t >= _onset + 500 ? 12 : 0));
    expect(a.verdict, isNot(BoaAiVerdict.response));
  });

  test('fidgeting infant who becomes still after the sound → stilling', () {
    final a = _run((s, t) {
      final dt = t - _onset;
      if (dt < 400) {
        // Continuous kicking before (and just after) onset.
        final k = t ~/ _dt;
        return s.frame(t, blobs: [
          Rectangle(12 + (k % 4) * 3, 10, 10, 8),
          Rectangle(40 - (k % 3) * 3, 28, 10, 8),
        ]);
      }
      return s.frame(t, blobs: [const Rectangle(12, 10, 10, 8), const Rectangle(40, 28, 10, 8)]);
    });
    expect(a.verdict, BoaAiVerdict.response);
    expect(a.responseType, BoaResponseType.stilling);
  });

  test('no baseline (analysis requested immediately) → inconclusive', () {
    final engine = BoaMotionEngine();
    final scene = _Scene();
    engine.process(scene.frame(0));
    expect(engine.analyzeTrial(onsetMs: 10).verdict, BoaAiVerdict.inconclusive);
  });

  test('downsampling from NV21-sized plane produces 64×48', () {
    final bytes = Uint8List(640 * 480)..fillRange(0, 640 * 480, 100);
    final f = LumaFrame.fromPlane(
        bytes: bytes, srcWidth: 640, srcHeight: 480, rowStride: 640, timestampMs: 0);
    expect(f.width, 64);
    expect(f.height, 48);
    expect(f.pixels.every((p) => p == 100), isTrue);
  });

  group('detection happens only during the 3-second sound', () {
    test('the test analyses exactly the 3 seconds of sound', () {
      expect(BoaController.stimulusMs, 3000);
      expect(BoaController.analysisPostMs, 0);
    });

    test('a reaction while the sound plays is detected', () {
      final a = _run(_armMovesBetween(1500, 2200), postMs: BoaController.analysisPostMs);
      expect(a.verdict, BoaAiVerdict.response);
      expect(a.latencyMs, inInclusiveRange(1450, 1700));
      expect(a.trace, hasLength(30)); // -3 s … +3 s
    });

    test('movement only after the sound has ended is not counted', () {
      final a = _run(_armMovesBetween(3400, 4200), postMs: BoaController.analysisPostMs);
      expect(a.verdict, BoaAiVerdict.noResponse);
      // With the old 5-second window the same movement counted as a reaction.
      expect(_run(_armMovesBetween(3400, 4200)).verdict, BoaAiVerdict.response);
    });
  });
}
