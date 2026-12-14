import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Dart side of the Android helpers in MainActivity.kt
/// (session video encoder, media volume, ambient noise meter).
class BoaNativeBridge {
  static const _channel = MethodChannel('baalshravya/boa_native');
  static const _noise = EventChannel('baalshravya/boa_noise');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  static Future<Map<String, dynamic>?> startRecording({
    required String path,
    required int width,
    required int height,
    required int stride,
    required int rotation,
    int bitRate = 1000000,
    int fps = 15,
  }) async {
    final r = await _channel.invokeMethod<Map>('startRecording', {
      'path': path,
      'width': width,
      'height': height,
      'stride': stride,
      'rotation': rotation,
      'bitRate': bitRate,
      'fps': fps,
    });
    return r?.cast<String, dynamic>();
  }

  static Future<bool> addFrame(Uint8List bytes, int tMs) async {
    final ok = await _channel.invokeMethod<bool>('addFrame', {'bytes': bytes, 't': tMs});
    return ok ?? false;
  }

  static Future<Map<String, dynamic>> stopRecording({bool discard = false}) async {
    final r = await _channel.invokeMethod<Map>(discard ? 'cancelRecording' : 'stopRecording');
    return (r ?? const {}).cast<String, dynamic>();
  }

  /// Sets media volume to maximum so the stimulus levels are played as designed
  /// (their loudness has not yet been measured per phone model). Returns false
  /// if not supported/allowed.
  static Future<bool> maximizeMediaVolume() async {
    if (!isSupported) return false;
    try {
      await _channel.invokeMethod('maximizeMediaVolume');
      return true;
    } catch (e) {
      debugPrint('[BoaNative] maximizeMediaVolume failed: $e');
      return false;
    }
  }

  static Future<void> restoreMediaVolume() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('restoreMediaVolume');
    } catch (e) {
      debugPrint('[BoaNative] restoreMediaVolume failed: $e');
    }
  }

  /// Keeps the display on during a test (a sleeping screen pauses the camera).
  static Future<void> keepScreenOn(bool on) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('keepScreenOn', {'on': on});
    } catch (_) {}
  }

  /// Raw microphone level in dBFS, every ~250 ms.
  static Stream<double> noiseDbfs() =>
      _noise.receiveBroadcastStream().map((e) => (e as num).toDouble());
}

/// Ambient room-noise estimate for the BOA test.
///
/// Converts microphone dBFS to an approximate dB SPL using the Android CDD
/// reference for the VOICE_RECOGNITION source (90 dB SPL @1 kHz ≙ RMS 2500).
/// This is an ESTIMATE — a calibrated sound level meter is still the
/// reference for clinical room qualification.
class BoaNoiseMeter {
  static const double cddOffsetDb = 112.35;

  StreamSubscription<double>? _sub;
  double? _level;
  bool _frozen = false;
  String? _error;

  /// Smoothed estimate in dB SPL, null until available.
  double? get level => _level;
  bool get isAvailable => _level != null;
  String? get error => _error;

  void start(void Function() onChanged) {
    if (_sub != null) return;
    if (!BoaNativeBridge.isSupported) {
      _error = 'btNoiseAndroidOnly'; // translation key
      return;
    }
    _sub = BoaNativeBridge.noiseDbfs().listen((dbfs) {
      if (_frozen) return;
      final spl = (dbfs + cddOffsetDb).clamp(20.0, 120.0);
      _level = _level == null ? spl : _level! * 0.7 + spl * 0.3;
      _error = null;
      onChanged();
    }, onError: (Object e) {
      _error = e is PlatformException ? (e.message ?? e.code) : e.toString();
      onChanged();
    });
  }

  /// Freeze while the stimulus plays — the microphone would measure the
  /// stimulus itself, not the room.
  void freeze(bool frozen) => _frozen = frozen;

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _frozen = false;
  }
}
