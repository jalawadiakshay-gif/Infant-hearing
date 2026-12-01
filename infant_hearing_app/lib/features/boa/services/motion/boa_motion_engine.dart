import 'dart:math';
import 'dart:typed_data';

import '../../domain/boa_models.dart';

/// A small grayscale (luma) frame, already downsampled for analysis.
class LumaFrame {
  final int width;
  final int height;

  /// Row-major luma values, length = width * height.
  final Uint8List pixels;

  /// Monotonic capture time in milliseconds.
  final int timestampMs;

  const LumaFrame(this.width, this.height, this.pixels, this.timestampMs);

  /// Target analysis resolution (landscape). Portrait sources are transposed
  /// in size only (48×64) — motion analysis is orientation-agnostic.
  static const int targetLong = 64;
  static const int targetShort = 48;

  /// Box-downsamples a luma plane (any stride / pixel stride) to 64×48.
  ///
  /// [lumaOf] is only used for packed formats (BGRA); for Y planes pass null.
  static LumaFrame fromPlane({
    required Uint8List bytes,
    required int srcWidth,
    required int srcHeight,
    required int rowStride,
    int pixelStride = 1,
    bool bgra = false,
    required int timestampMs,
  }) {
    final landscape = srcWidth >= srcHeight;
    final w = landscape ? targetLong : targetShort;
    final h = landscape ? targetShort : targetLong;
    final out = Uint8List(w * h);
    final bx = srcWidth / w;
    final by = srcHeight / h;
    // 4×4 samples per output pixel — enough to average out sensor noise.
    const samples = 4;
    final stepX = max(1, (bx / samples).floor());
    final stepY = max(1, (by / samples).floor());
    final bpp = bgra ? 4 : pixelStride;

    for (var oy = 0; oy < h; oy++) {
      final y0 = (oy * by).floor();
      for (var ox = 0; ox < w; ox++) {
        final x0 = (ox * bx).floor();
        var sum = 0;
        var n = 0;
        for (var sy = 0; sy < samples; sy++) {
          final y = y0 + sy * stepY;
          if (y >= srcHeight) break;
          final rowBase = y * rowStride;
          for (var sx = 0; sx < samples; sx++) {
            final x = x0 + sx * stepX;
            if (x >= srcWidth) break;
            final i = rowBase + x * bpp;
            if (bgra) {
              if (i + 2 >= bytes.length) continue;
              // ITU-R BT.601 luma from B,G,R
              sum += (29 * bytes[i] + 150 * bytes[i + 1] + 77 * bytes[i + 2]) >> 8;
            } else {
              if (i >= bytes.length) continue;
              sum += bytes[i];
            }
            n++;
          }
        }
        out[oy * w + ox] = n > 0 ? sum ~/ n : 0;
      }
    }
    return LumaFrame(w, h, out, timestampMs);
  }
}

/// Per-frame motion measurement.
class MotionSample {
  final int tMs;

  /// Motion energy: mean residual (luma levels) of the most active quarter of
  /// the framed region after camera-shift and exposure compensation.
  final double energy;

  /// Fraction of grid cells in the framed region that are moving (0–1).
  final double activeFraction;

  /// Frame rejected for analysis (camera moved, exposure jump, device shake).
  final bool artifact;

  /// First frame after a (re)start — has no previous frame to compare with.
  final bool warmup;

  /// Mean luma of the framed region (0–255).
  final double brightness;

  /// Luma standard deviation of the framed region (scene "has content").
  final double contrast;

  const MotionSample({
    required this.tMs,
    required this.energy,
    required this.activeFraction,
    required this.artifact,
    required this.warmup,
    required this.brightness,
    required this.contrast,
  });

  bool get usable => !artifact && !warmup;
}

class _EyeSample {
  final int tMs;
  final double openness;
  const _EyeSample(this.tMs, this.openness);
}

/// Live baseline statistics (for the on-screen motion graph).
class MotionBaseline {
  final double median;
  final double sigma;
  final double activity;
  const MotionBaseline(this.median, this.sigma, this.activity);

  double threshold(double z) => median + z * sigma;
}

/// Face-independent infant motion detector for Behavioural Observation
/// Audiometry.
///
/// WHY NOT FACE/POSE MODELS: ML Kit face and pose models are trained on adults
/// and frequently fail on infants (small faces, lying supine, swaddled, partial
/// views). BOA responses are also often *body* behaviours — startle, limb
/// movement, stilling — that face landmarks cannot see. This engine therefore
/// measures whole-scene movement inside a framing guide, with:
///
///  * camera-shift compensation (integer block matching, ±3 px at 64×48),
///  * exposure compensation (mean-normalised differencing),
///  * per-cell adaptive noise floors,
///  * rejection of frames during device shake (gyroscope) or lighting jumps,
///  * per-trial robust statistics: the response window is compared with the
///    infant's own pre-stimulus baseline using median/MAD z-scores, and a
///    response must be SUSTAINED (≥2 consecutive frames) to count.
///
/// It is a deterministic signal-processing model — no training data required,
/// fully explainable, and fast enough for low-end phones (< 2 ms per frame).
/// Thresholds below are starting values and should be validated against
/// clinician-labelled session videos (which the app now records with
/// per-trial markers for exactly this purpose).
class BoaMotionEngine {
  // ── Tunables ────────────────────────────────────────────────────────────────
  static const double roiFraction = 0.80; // central 80% × 80% framing guide
  static const int maxShift = 3;          // camera-shift search radius (px)
  static const int artifactShift = 2;     // shift ≥ this ⇒ camera moved
  static const double ringJumpMin = 4.0;  // background change no shift explains ⇒ camera jumped
  static const double exposureJump = 20;  // luma jump ⇒ auto-exposure/lighting
  static const double zOn = 3.5;          // response onset threshold (robust z)
  static const double minAbsRise = 1.0;   // and ≥ this many luma levels
  static const int sustainFrames = 2;     // consecutive frames above threshold
  static const int baselineMs = 3000;     // pre-stimulus baseline window
  static const int responseStartMs = 200; // ignore reflex-impossible latencies
  static const int historyMs = 30000;

  final List<MotionSample> _history = [];
  final List<_EyeSample> _eyes = [];
  LumaFrame? _prev;
  List<double>? _cellNoise;
  double? _ringNoise;

  List<MotionSample> get history => List.unmodifiable(_history);
  MotionSample? get latest => _history.isEmpty ? null : _history.last;

  void reset() {
    _history.clear();
    _eyes.clear();
    _prev = null;
    _cellNoise = null;
    _ringNoise = null;
  }

  /// True when the whole picture moved by 2–8 px between two frames: one
  /// shift of the entire (half-resolution) picture then explains the change
  /// far better than no shift. Exposure [offset] is removed first.
  static bool _wholePictureJump(Uint8List cur, Uint8List prev, int w, int h, double offset) {
    final hw = w ~/ 2, hh = h ~/ 2;
    const r = 4; // ±4 half-resolution px = ±8 px
    if (hw < 4 * r || hh < 3 * r) return false;
    final a = Float64List(hw * hh), b = Float64List(hw * hh);
    for (var y = 0; y < hh; y++) {
      for (var x = 0; x < hw; x++) {
        final i = 2 * y * w + 2 * x;
        a[y * hw + x] = (cur[i] + cur[i + 1] + cur[i + w] + cur[i + w + 1]) / 4 - offset;
        b[y * hw + x] = (prev[i] + prev[i + 1] + prev[i + w] + prev[i + w + 1]) / 4;
      }
    }
    double sadAt(int dx, int dy) {
      var s = 0.0;
      for (var y = r; y < hh - r; y++) {
        final aRow = y * hw, bRow = (y + dy) * hw + dx;
        for (var x = r; x < hw - r; x++) {
          s += (a[aRow + x] - b[bRow + x]).abs();
        }
      }
      return s;
    }

    final n = (hw - 2 * r) * (hh - 2 * r);
    final s0 = sadAt(0, 0);
    if (s0 / n < 2.0) return false; // nothing changed beyond sensor noise
    var best = s0;
    var moved = false;
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        if (dx == 0 && dy == 0) continue;
        final s = sadAt(dx, dy);
        if (s < best) {
          best = s;
          moved = true;
        }
      }
    }
    return moved && best < 0.5 * s0;
  }

  /// Optional auxiliary signal: eye openness (0 closed – 1 open) when a face
  /// happens to be visible. Never required.
  void addEyeSample(int tMs, double openness) {
    _eyes.add(_EyeSample(tMs, openness));
    _eyes.removeWhere((e) => e.tMs < tMs - historyMs);
  }

  /// Processes one frame. [deviceMoving] should be true while the phone itself
  /// is being moved (gyroscope), so the frame is not mistaken for infant motion.
  MotionSample process(LumaFrame f, {bool deviceMoving = false}) {
    final w = f.width, h = f.height;
    final cols = w >= h ? 8 : 6;
    final rows = w >= h ? 6 : 8;
    final nCells = cols * rows;

    // Interior of the framing guide, inset so shifted reads stay in-bounds.
    final rx0 = ((1 - roiFraction) / 2 * w).round();
    final ry0 = ((1 - roiFraction) / 2 * h).round();
    final ix0 = rx0 + maxShift, iy0 = ry0 + maxShift;
    final ix1 = w - rx0 - maxShift, iy1 = h - ry0 - maxShift;
    final iw = ix1 - ix0, ih = iy1 - iy0;

    final cur = f.pixels;
    var sumCur = 0.0, sumSqCur = 0.0;
    for (var y = iy0; y < iy1; y++) {
      for (var x = ix0; x < ix1; x++) {
        final v = cur[y * w + x].toDouble();
        sumCur += v;
        sumSqCur += v * v;
      }
    }
    final nPix = iw * ih;
    final meanCur = sumCur / nPix;
    final contrast = sqrt(max(0.0, sumSqCur / nPix - meanCur * meanCur));

    final prev = _prev;
    _prev = f;
    if (prev == null || prev.width != w || prev.height != h) {
      _cellNoise = null;
      _ringNoise = null;
      return _push(MotionSample(
        tMs: f.timestampMs, energy: 0, activeFraction: 0, artifact: false,
        warmup: true, brightness: meanCur, contrast: contrast,
      ));
    }

    final p = prev.pixels;

    // ── Exposure change: MEDIAN frame difference ───────────────────────────
    // A median is unaffected by the infant's own (local) movement, unlike a
    // mean, which a single bright moving limb would shift for every pixel.
    final hist = List<int>.filled(511, 0);
    var nHist = 0;
    for (var y = maxShift; y < h - maxShift; y++) {
      for (var x = maxShift; x < w - maxShift; x++) {
        final i = y * w + x;
        hist[cur[i] - p[i] + 255]++;
        nHist++;
      }
    }
    var acc = 0, medIdx = 0;
    while (medIdx < 510 && acc + hist[medIdx] <= nHist ~/ 2) {
      acc += hist[medIdx];
      medIdx++;
    }
    final offset = (medIdx - 255).toDouble();

    // ── Camera-shift estimation on the BACKGROUND MARGIN ───────────────────
    // The infant is framed inside the guide; the outer ring is cot/background.
    // Estimating shift there means a large infant jerking sideways is never
    // mistaken for the camera moving (and is not "compensated away").
    final ringX0 = maxShift, ringX1 = w - maxShift;
    final ringY0 = maxShift, ringY1 = h - maxShift;
    bool inRing(int x, int y) =>
        x < rx0 || x >= w - rx0 || y < ry0 || y >= h - ry0;
    double sad(int dx, int dy) {
      var s = 0.0;
      for (var y = ringY0; y < ringY1; y++) {
        final cRow = y * w, pRow = (y + dy) * w + dx;
        for (var x = ringX0; x < ringX1; x++) {
          if (!inRing(x, y)) continue;
          s += (cur[cRow + x] - offset - p[pRow + x]).abs();
        }
      }
      return s;
    }

    final sad0 = sad(0, 0);
    var bestDx = 0, bestDy = 0;
    var best = sad0;
    for (var dy = -maxShift; dy <= maxShift; dy++) {
      for (var dx = -maxShift; dx <= maxShift; dx++) {
        if (dx == 0 && dy == 0) continue;
        final s = sad(dx, dy);
        if (s < best) {
          best = s;
          bestDx = dx;
          bestDy = dy;
        }
      }
    }
    // Only accept a shift if it explains the background change clearly better
    // than "no shift" (otherwise it is just sensor noise).
    if (best > 0.7 * sad0) {
      bestDx = 0;
      bestDy = 0;
    }
    final shiftMag = max(bestDx.abs(), bestDy.abs());

    // ── Background change that no small shift explains ─────────────────────
    // A jump larger than the ±maxShift search (a knocked stand, a phone
    // without a gyroscope being moved) leaves the whole background ring
    // changed with no matching shift. Without this check those frames looked
    // like a huge infant movement — a false "reacted". Local infant movement
    // reaching into the ring changes only a small part of it.
    var ringPixels = 0;
    for (var y = ringY0; y < ringY1; y++) {
      for (var x = ringX0; x < ringX1; x++) {
        if (inRing(x, y)) ringPixels++;
      }
    }
    final ringResidual = (shiftMag > 0 ? best : sad0) / max(1, ringPixels);
    final ringNoise = _ringNoise ??= max(ringResidual, 0.5);
    final ringJump = ringResidual > max(4 * ringNoise, ringJumpMin);

    // Patterned bedsheets repeat every few pixels, so the ±3 px ring search
    // can "explain" a big jump with a wrong small shift. Matching the whole
    // picture over a wider range finds the real jump: infant movement never
    // makes the whole picture line up again.
    final wholeJump = _wholePictureJump(cur, p, w, h, offset);

    // ── Residual motion per grid cell ──────────────────────────────────────
    final cellSum = List<double>.filled(nCells, 0);
    final cellCount = List<int>.filled(nCells, 0);
    for (var y = iy0; y < iy1; y++) {
      final cy = ((y - iy0) * rows) ~/ ih;
      final cRow = y * w, pRow = (y + bestDy) * w + bestDx;
      for (var x = ix0; x < ix1; x++) {
        final cx = ((x - ix0) * cols) ~/ iw;
        final r = (cur[cRow + x] - offset - p[pRow + x]).abs();
        final c = cy * cols + cx;
        cellSum[c] += r;
        cellCount[c]++;
      }
    }
    final cellE = List<double>.generate(
        nCells, (i) => cellCount[i] > 0 ? cellSum[i] / cellCount[i] : 0.0);

    final artifact = deviceMoving ||
        shiftMag >= artifactShift ||
        ringJump ||
        wholeJump ||
        offset.abs() > exposureJump;
    if (!artifact) {
      _ringNoise = max(0.5, ringNoise + 0.05 * (ringResidual - ringNoise));
    }

    // Per-cell adaptive noise floor (only learns from quiet, clean frames).
    final noise = _cellNoise ??= List<double>.from(cellE.map((e) => max(e, 0.5)));
    var active = 0;
    for (var i = 0; i < nCells; i++) {
      final thr = max(3 * noise[i], 2.5);
      if (cellE[i] > thr) active++;
      if (!artifact && cellE[i] < 3 * noise[i]) {
        noise[i] = max(0.5, noise[i] + 0.05 * (cellE[i] - noise[i]));
      }
    }

    // Energy = mean of the most active quarter of cells. Infant movement is
    // usually local (a limb, the head); averaging over the whole frame would
    // dilute it 4–16×.
    final sorted = List<double>.from(cellE)..sort((a, b) => b.compareTo(a));
    final k = max(1, nCells ~/ 4);
    var top = 0.0;
    for (var i = 0; i < k; i++) {
      top += sorted[i];
    }

    return _push(MotionSample(
      tMs: f.timestampMs,
      energy: top / k,
      activeFraction: active / nCells,
      artifact: artifact,
      warmup: false,
      brightness: meanCur,
      contrast: contrast,
    ));
  }

  MotionSample _push(MotionSample s) {
    _history.add(s);
    final cutoff = s.tMs - historyMs;
    var drop = 0;
    while (drop < _history.length && _history[drop].tMs < cutoff) {
      drop++;
    }
    if (drop > 0) _history.removeRange(0, drop);
    return s;
  }

  /// Baseline over the [baselineMs] before [atMs] (usable frames only).
  MotionBaseline? baselineBefore(int atMs) {
    final b = _history
        .where((s) => s.usable && s.tMs < atMs && s.tMs >= atMs - baselineMs)
        .toList();
    if (b.length < 6) return null;
    final e = b.map((s) => s.energy).toList();
    final med = _median(e);
    final mad = _median(e.map((v) => (v - med).abs()).toList()) * 1.4826;
    // Floors stop a perfectly static scene from making every flicker "huge".
    final sigma = max(mad, max(0.15 * med, 0.4));
    final act = _median(b.map((s) => s.activeFraction).toList());
    return MotionBaseline(med, sigma, act);
  }

  /// Analyses the response to a stimulus that started at [onsetMs].
  ///
  /// The response window is [onset+200 ms, onset+stimulus+post]. Call this
  /// once the window has elapsed (or earlier for a partial analysis).
  BoaTrialAnalysis analyzeTrial({
    required int onsetMs,
    int stimulusMs = 3000,
    int postMs = 2000,
  }) {
    final windowEnd = onsetMs + stimulusMs + postMs;
    final trace = _trace(onsetMs, windowEnd);

    final base = baselineBefore(onsetMs);
    if (base == null) {
      return _inconclusive('not enough stable video before the sound '
          '(keep the phone still for 3 s)', trace: trace);
    }

    final window = _history
        .where((s) => !s.warmup &&
            s.tMs >= onsetMs + responseStartMs && s.tMs <= windowEnd)
        .toList();
    if (window.length < 6) {
      return _inconclusive('too few video frames in the response window',
          trace: trace, baseline: base);
    }
    final artifactFraction =
        window.where((s) => s.artifact).length / window.length;
    final valid = window.where((s) => s.usable).toList();
    if (artifactFraction > 0.4 || valid.length < 5) {
      return _inconclusive('camera moved or lighting changed during the trial '
          '— place the phone on a stable support',
          trace: trace, baseline: base, artifactFraction: artifactFraction);
    }

    double z(MotionSample s) => (s.energy - base.median) / base.sigma;

    // ── 1. Sustained movement onset ────────────────────────────────────────
    var peakZ = double.negativeInfinity;
    var peakA = 0.0;
    int? onsetT;
    var run = 0;
    int? lastT;
    for (final s in valid) {
      final zs = z(s);
      if (zs > peakZ) peakZ = zs;
      final contiguous = lastT == null || s.tMs - lastT <= 250;
      final above = zs >= zOn && s.energy >= base.median + minAbsRise;
      if (above) {
        run = contiguous ? run + 1 : 1;
        if (run >= sustainFrames && onsetT == null) {
          // Latency = first frame of the sustained run.
          final idx = valid.indexOf(s) - (sustainFrames - 1);
          onsetT = valid[max(0, idx)].tMs;
        }
        if (s.activeFraction > peakA) peakA = s.activeFraction;
      } else {
        run = 0;
      }
      lastT = s.tMs;
    }
    if (peakZ == double.negativeInfinity) peakZ = 0;
    final quality = (1 - artifactFraction).clamp(0.0, 1.0);

    if (onsetT != null) {
      final latency = onsetT - onsetMs;
      final isStartle = peakA >= 0.35 && latency <= 1500;
      final conf = (0.55 + 0.44 * (1 - exp(-(peakZ - zOn) / 2.5))) * quality;
      return BoaTrialAnalysis(
        verdict: BoaAiVerdict.response,
        responseType:
            isStartle ? BoaResponseType.startle : BoaResponseType.bodyMovement,
        confidence: conf.clamp(0.0, 0.99),
        latencyMs: latency,
        peakZ: peakZ,
        peakActiveFraction: peakA,
        artifactFraction: artifactFraction,
        baselineActivity: base.activity,
        reason: '${isStartle ? 'Whole-body startle' : 'Movement'} '
            '${peakZ.toStringAsFixed(1)}× above the infant\'s own pre-sound '
            'variability, starting $latency ms after sound onset'
            '${isStartle ? ', involving ${(peakA * 100).round()}% of the frame' : ''}.',
        trace: trace,
      );
    }

    // ── 2. Stilling: ongoing activity stops after the sound ────────────────
    if (base.activity >= 0.06 && base.median >= 2.0) {
      const needMs = 1000;
      int? quietStart;
      for (final s in valid) {
        if (s.energy <= 0.4 * base.median) {
          quietStart ??= s.tMs;
          if (s.tMs - quietStart >= needMs) {
            return BoaTrialAnalysis(
              verdict: BoaAiVerdict.response,
              responseType: BoaResponseType.stilling,
              confidence: (0.6 * quality).clamp(0.0, 0.99),
              latencyMs: quietStart - onsetMs,
              peakZ: peakZ,
              peakActiveFraction: 0,
              artifactFraction: artifactFraction,
              baselineActivity: base.activity,
              reason: 'Infant was moving before the sound and became still '
                  'for over 1 s, starting ${quietStart - onsetMs} ms after onset.',
              trace: trace,
            );
          }
        } else {
          quietStart = null;
        }
      }
    }

    // ── 3. Eye opening (only if a face was visible — auxiliary signal) ─────
    final eyeBase = _eyes
        .where((e) => e.tMs < onsetMs && e.tMs >= onsetMs - baselineMs)
        .map((e) => e.openness)
        .toList();
    final eyeWin = _eyes
        .where((e) => e.tMs >= onsetMs + responseStartMs && e.tMs <= windowEnd)
        .toList();
    if (eyeBase.length >= 3 && eyeWin.length >= 2) {
      final b = _median(eyeBase);
      for (var i = 1; i < eyeWin.length; i++) {
        final pair = (eyeWin[i].openness + eyeWin[i - 1].openness) / 2;
        if (b < 0.4 && pair > b + 0.3) {
          return BoaTrialAnalysis(
            verdict: BoaAiVerdict.response,
            responseType: BoaResponseType.eyeOpening,
            confidence: (0.6 * quality).clamp(0.0, 0.99),
            latencyMs: eyeWin[i - 1].tMs - onsetMs,
            peakZ: peakZ,
            peakActiveFraction: 0,
            artifactFraction: artifactFraction,
            baselineActivity: base.activity,
            reason: 'Eyes opened after the sound (arousal response).',
            trace: trace,
          );
        }
      }
    }

    // ── 4. No response — unless the infant was too active to judge ─────────
    if (base.activity > 0.35) {
      return _inconclusive('infant was moving a lot before the sound — '
          'settle the infant and repeat',
          trace: trace, baseline: base, artifactFraction: artifactFraction);
    }
    final conf = (0.5 + 0.45 * (1 - (peakZ / zOn).clamp(0.0, 1.0))) * quality;
    return BoaTrialAnalysis(
      verdict: BoaAiVerdict.noResponse,
      responseType: BoaResponseType.none,
      confidence: conf.clamp(0.0, 0.99),
      peakZ: peakZ,
      peakActiveFraction: 0,
      artifactFraction: artifactFraction,
      baselineActivity: base.activity,
      reason: 'No sustained movement above the infant\'s pre-sound variability '
          '(peak ${peakZ.toStringAsFixed(1)}, threshold ${zOn.toStringAsFixed(1)}).',
      trace: trace,
    );
  }

  BoaTrialAnalysis _inconclusive(String reason, {
    required List<double> trace,
    MotionBaseline? baseline,
    double artifactFraction = 0,
  }) =>
      BoaTrialAnalysis(
        verdict: BoaAiVerdict.inconclusive,
        responseType: BoaResponseType.none,
        confidence: 0,
        peakZ: 0,
        peakActiveFraction: 0,
        artifactFraction: artifactFraction,
        baselineActivity: baseline?.activity ?? 0,
        reason: reason,
        trace: trace,
      );

  /// Z-score trace, 200 ms bins from 3 s before onset to the end of the
  /// detection window ([windowEnd]).
  List<double> _trace(int onsetMs, int windowEnd) {
    final base = baselineBefore(onsetMs);
    if (base == null) return const [];
    final bins = max(0,
        ((windowEnd - onsetMs - BoaTrialAnalysis.traceStartMs) / BoaTrialAnalysis.traceBinMs).ceil());
    final out = <double>[];
    for (var b = 0; b < bins; b++) {
      final t0 = onsetMs + BoaTrialAnalysis.traceStartMs +
          b * BoaTrialAnalysis.traceBinMs;
      final t1 = t0 + BoaTrialAnalysis.traceBinMs;
      var mx = 0.0;
      for (final s in _history) {
        if (s.usable && s.tMs >= t0 && s.tMs < t1) {
          mx = max(mx, (s.energy - base.median) / base.sigma);
        }
      }
      out.add(double.parse(mx.toStringAsFixed(1)));
    }
    return out;
  }

  static double _median(List<double> v) {
    if (v.isEmpty) return 0;
    final s = List<double>.from(v)..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }
}
