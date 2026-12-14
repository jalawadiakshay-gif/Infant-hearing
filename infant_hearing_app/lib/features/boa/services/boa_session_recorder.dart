import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'boa_native_bridge.dart';

class BoaRecordingResult {
  final String? path;
  final int durationMs;
  final String? error;
  const BoaRecordingResult({this.path, this.durationMs = 0, this.error});
  bool get ok => path != null;
}

/// Records the COMPLETE BOA session (first stimulus → final response) while
/// keeping the analysis frame stream alive.
///
///  * Android: frames from the image stream are encoded natively
///    (BoaVideoEncoder.kt). CameraX cannot record + stream concurrently on
///    most devices, so this is the only way to get both everywhere.
///  * iOS: the camera plugin records and streams at the same time.
///
/// Trial stimulus onsets are converted to offsets inside the video with
/// [offsetOf], so reviewers can jump straight to each trial.
class BoaSessionRecorder {
  bool _recording = false;
  bool _native = false;
  bool _starting = false;
  int? _t0Ms; // monotonic time of the first recorded frame
  int _lastFrameMs = 0;
  String? _path;
  int _droppedFrames = 0;
  CameraController? _iosCamera;

  bool get isRecording => _recording;
  int? get startedAtMs => _t0Ms;
  int get droppedFrames => _droppedFrames;

  /// Elapsed recording time in ms at monotonic time [nowMs].
  int elapsedMs(int nowMs) => _t0Ms == null ? 0 : nowMs - _t0Ms!;

  /// Position of monotonic time [tMs] inside the video, or null.
  int? offsetOf(int tMs) => _t0Ms == null ? null : max0(tMs - _t0Ms!);

  static int max0(int v) => v < 0 ? 0 : v;

  /// Where session videos are kept on the phone (a folder per baby).
  static Future<Directory> videosFolder() async {
    final dir = await getApplicationDocumentsDirectory();
    return Directory('${dir.path}/BaalshravyaVideos');
  }

  static Future<String> newSessionPath(String childKey) async {
    final folder = Directory('${(await videosFolder()).path}/$childKey');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    return '${folder.path}/BOA_${DateTime.now().millisecondsSinceEpoch}.mp4';
  }

  /// Starts recording. On Android, [sampleFrame] (any recent frame) gives the
  /// stream geometry; [rotation] is the sensor orientation so playback is
  /// upright. On iOS, [onFrame] keeps analysis running during recording.
  Future<bool> start({
    required CameraController camera,
    required String path,
    required int nowMs,
    CameraImage? sampleFrame,
    required int rotation,
    required void Function(CameraImage) onFrame,
  }) async {
    if (_recording || _starting) return _recording;
    _starting = true;
    _droppedFrames = 0;
    _t0Ms = null;
    _path = path;
    try {
      if (BoaNativeBridge.isSupported) {
        final f = sampleFrame;
        if (f == null || f.planes.length != 1) {
          // Not NV21 single-plane — cannot encode natively.
          debugPrint('[BoaRec] No NV21 frame available; cannot start native recording.');
          return false;
        }
        await BoaNativeBridge.startRecording(
          path: path,
          width: f.width,
          height: f.height,
          stride: f.planes.first.bytesPerRow,
          rotation: rotation,
        );
        _native = true;
        _recording = true;
      } else {
        if (camera.value.isStreamingImages) await camera.stopImageStream();
        await camera.startVideoRecording(onAvailable: onFrame);
        _iosCamera = camera;
        _native = false;
        _recording = true;
        _t0Ms = nowMs;
      }
      return true;
    } catch (e) {
      debugPrint('[BoaRec] start failed: $e');
      _recording = false;
      return false;
    } finally {
      _starting = false;
    }
  }

  /// Feeds one analysis frame to the encoder (Android only; no-op on iOS).
  void addFrame(CameraImage img, int tMs) {
    if (!_recording || !_native || img.planes.length != 1) return;
    if (tMs <= _lastFrameMs) return;
    _lastFrameMs = tMs;
    _t0Ms ??= tMs;
    BoaNativeBridge.addFrame(img.planes.first.bytes, tMs).then((ok) {
      if (!ok) _droppedFrames++;
    }).catchError((Object e) {
      _droppedFrames++;
      return null;
    });
  }

  /// Finishes the file. With [discard] the partial file is deleted.
  Future<BoaRecordingResult> stop({required int nowMs, bool discard = false}) async {
    if (!_recording) return const BoaRecordingResult(error: 'Not recording');
    _recording = false;
    final duration = elapsedMs(nowMs);
    try {
      if (_native) {
        final r = await BoaNativeBridge.stopRecording(discard: discard);
        if (discard) return const BoaRecordingResult();
        final p = r['path'] as String?;
        return BoaRecordingResult(
          path: p,
          durationMs: (r['durationMs'] as num?)?.toInt() ?? duration,
          error: p == null ? (r['error'] as String? ?? 'Encoder produced no video') : null,
        );
      } else {
        final cam = _iosCamera;
        _iosCamera = null;
        if (cam == null || !cam.value.isRecordingVideo) {
          return const BoaRecordingResult(error: 'Camera was not recording');
        }
        final file = await cam.stopVideoRecording();
        if (discard) {
          try { await File(file.path).delete(); } catch (_) {}
          return const BoaRecordingResult();
        }
        final dest = _path ?? file.path;
        await File(file.path).copy(dest);
        try { await File(file.path).delete(); } catch (_) {}
        return BoaRecordingResult(path: dest, durationMs: duration);
      }
    } catch (e) {
      debugPrint('[BoaRec] stop failed: $e');
      return BoaRecordingResult(error: e.toString());
    }
  }
}
