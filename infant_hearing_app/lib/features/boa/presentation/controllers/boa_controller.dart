import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:infant_hearing_app/core/services/tts_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../../data/models/v2/screening.dart';
import '../../../../data/services/v2/app_firestore_service.dart';
import '../../../../data/services/v2/media_upload_queue.dart';
import '../../domain/boa_models.dart';
import '../../domain/boa_protocol.dart';
import '../../services/boa_audio_service.dart';
import '../../services/boa_cv_service.dart';
import '../../services/boa_native_bridge.dart';
import '../../services/boa_session_recorder.dart';
import '../../services/motion/boa_motion_engine.dart';
import '../state/boa_state.dart';

/// Outcome of [BoaController.submitResult], for the result screen to show.
class BoaSubmitResult {
  final bool saved;
  final String? info;    // success detail (e.g. video uploading in background)
  final String? warning; // saved, but something needs attention
  final String? error;   // not saved
  const BoaSubmitResult({required this.saved, this.info, this.warning, this.error});
}

/// Controller for the Behavioural Observation Audiometry test.
///
/// PIPELINE (per camera frame, ~15 fps):
///   camera stream ─┬─► BoaMotionEngine   (primary, face-independent)
///                  ├─► BoaSessionRecorder (complete session video)
///                  └─► BoaCvService       (every 4th frame — optional eye
///                                          state when a face is visible)
///   gyroscope ─────► marks frames where the PHONE moved (rejected)
///   microphone ────► ambient noise estimate (frozen during stimuli)
///
/// FLOW: the person presses 70, 45 or 90 dB ([playLevel]). The sound (tone
/// or "ba ba ba" voice, 3 s) starts at once; the camera's motion analysis OF
/// THOSE 3 SECONDS — compared with the 3 s before the press — is recorded as
/// the answer, and the person can change it. When the camera cannot decide,
/// the person answers. [BoaProtocol] suggests the next sound and decides the
/// result. Who decided, the AI result, video offset and motion trace are
/// stored with every trial for audit and review.
class BoaController extends ChangeNotifier {
  final AppFirestoreService? firestoreService;
  final MediaUploadQueue? uploadQueue;
  final TtsService _ttsService;

  final BoaAudioService _audio = BoaAudioService();
  final BoaCvService _faceProbe = BoaCvService();
  final BoaMotionEngine _motion = BoaMotionEngine();
  final BoaSessionRecorder _recorder = BoaSessionRecorder();
  final BoaNoiseMeter _noise = BoaNoiseMeter();
  final Stopwatch _clock = Stopwatch()..start();

  BoaState _state = const BoaState();
  bool _disposed = false;
  bool _initializing = false;

  // Camera
  CameraController? _camera;
  Future<void>? _cameraInit; // single-flight guard for camera (re)initialisation
  CameraImage? _lastFrame;
  int _lastFrameMs = -1000;
  int _framesSeen = 0;
  bool _faceBusy = false;
  int _lastUiMs = 0;

  // Sensors
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  int _lastShakeMs = -10000;
  static const double _gyroShakeRadS = 0.35;

  // Trial bookkeeping
  int? _onsetMs;
  int? _lastWindowEnd; // end of the last sound's detection window
  Future<void>? _finishing;
  Timer? _deferredAnalysisTimer;
  void Function()? _pendingDeferred;
  int? _onsetVideoOffsetMs;
  double? _onsetNoise;
  int _trialToken = 0; // invalidates async steps of aborted trials
  bool _volumeMaxed = false;
  bool _videoSubmitted = false;
  String? _childKey;

  /// Parent / guardian consent to video-record this session. Without it the
  /// test runs normally (live motion analysis) but nothing is recorded.
  bool _videoConsent = true;
  bool get videoConsent => _videoConsent;
  void setVideoConsent(bool consent) {
    _videoConsent = consent;
  }

  // Timers
  Timer? _progressTimer;
  Timer? _analysisTimer;
  Timer? _settleTimer;
  Timer? _recTicker;
  Timer? _unfreezeNoiseTimer;

  static const int stimulusMs = 3000;
  /// Detection happens only while the 3-second sound plays (onset … onset+3 s).
  static const int analysisPostMs = 0;
  /// Pause after every sound before the next may play: the baby settles,
  /// and this quiet time is the next sound's baseline (the motion engine
  /// compares the 3 s before a sound with the 3 s of sound).
  static const int settleSeconds = 3;

  BoaController({
    this.firestoreService,
    this.uploadQueue,
    required TtsService ttsService,
  }) : _ttsService = ttsService;

  BoaState get state => _state;
  CameraController? get cameraController => _camera;
  int get _now => _clock.elapsedMilliseconds;

  // ══════════════════════════════════════════════════════════════════════════
  // Lifecycle
  // ══════════════════════════════════════════════════════════════════════════

  /// Opens the camera and sensors. Called by the test screen; idempotent.
  /// [childKey] names the folder the session video is stored in.
  Future<void> initialize({String? childKey}) async {
    if (_disposed || _initializing) return;
    _childKey = childKey ?? _childKey;
    if (_camera != null && _camera!.value.isInitialized) return;
    _initializing = true;
    try {
      if (_state.isComplete) await reset(); // previous session's result was left
      _set(_state.copyWith(errorMessage: null));
      await _ttsService.initialize();
      await _audio.preloadAssets();
      _startNoiseMeter();
      _startGyro();
      await _initializeCamera();
    } finally {
      _initializing = false;
    }
  }

  void setInfantAge(int months) => _faceProbe.setInfantAge(months);

  /// Single-flight: a resume (e.g. after the camera permission dialog) while
  /// an initialisation is still running must not open the camera twice.
  Future<void> _initializeCamera() =>
      _cameraInit ??= _doInitializeCamera().whenComplete(() => _cameraInit = null);

  Future<void> _doInitializeCamera() async {
    if (_disposed) return;
    await _disposeCamera();

    List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } catch (e) {
      _set(_state.copyWith(errorMessage: 'btErrCameraAccess'));
      return;
    }
    if (cameras.isEmpty) {
      _set(_state.copyWith(errorMessage: 'btErrNoCamera'));
      return;
    }
    final target = cameras.firstWhere(
      (c) => c.lensDirection == _state.lensDirection,
      orElse: () => cameras.first,
    );

    final cam = CameraController(
      target,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup:
          Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.nv21,
    );
    try {
      await cam.initialize();
    } catch (e) {
      final denied = e is CameraException &&
          (e.code == 'CameraAccessDenied' || e.code == 'CameraAccessDeniedWithoutPrompt');
      _set(_state.copyWith(
        errorMessage: denied ? 'btErrCameraDenied' : 'btErrCameraFailed',
        isCameraInitialized: false,
      ));
      await cam.dispose();
      return;
    }
    if (_disposed) {
      await cam.dispose();
      return;
    }
    _camera = cam;
    try {
      await cam.startImageStream(_onFrame);
    } catch (e) {
      debugPrint('[BoaCtrl] startImageStream failed: $e');
    }
    _set(_state.copyWith(
      isCameraInitialized: true,
      lensDirection: target.lensDirection,
      phase: _state.isReadyPhase ? BoaTestPhase.infantDetection : _state.phase,
      errorMessage: null,
    ));
  }

  Future<void> _disposeCamera() async {
    final cam = _camera;
    _camera = null;
    _lastFrame = null;
    if (cam == null) return;
    try {
      if (cam.value.isStreamingImages) await cam.stopImageStream();
    } catch (_) {}
    try {
      await cam.dispose();
    } catch (_) {}
  }

  void _startGyro() {
    if (_gyroSub != null) return;
    try {
      _gyroSub = gyroscopeEventStream(
        samplingPeriod: const Duration(milliseconds: 50),
      ).listen((e) {
        final w = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
        if (w > _gyroShakeRadS) _lastShakeMs = _now;
      }, onError: (Object e) => debugPrint('[BoaCtrl] Gyroscope unavailable: $e'));
    } catch (e) {
      debugPrint('[BoaCtrl] Gyroscope unavailable: $e');
    }
  }

  void _startNoiseMeter() {
    _noise.start(() {
      if (_disposed) return;
      _set(_state.copyWith(noiseLevel: _noise.level, noiseError: _noise.error));
    });
    if (_noise.error != null) _set(_state.copyWith(noiseError: _noise.error));
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Frame pipeline
  // ══════════════════════════════════════════════════════════════════════════

  void _onFrame(CameraImage img) {
    if (_disposed) return;
    final t = _now;
    if (t - _lastFrameMs < 60) return; // ~15 fps
    _lastFrameMs = t;
    _lastFrame = img;
    _framesSeen++;

    _recorder.addFrame(img, t);

    final luma = _toLuma(img, t);
    if (luma == null) return;
    final moving = t - _lastShakeMs < 300;
    final sample = _motion.process(luma, deviceMoving: moving);

    if (_framesSeen % 4 == 0 && !_faceBusy) _probeFace(img, t);

    if (t - _lastUiMs >= 100) {
      _lastUiMs = t;
      _publishLive(sample, moving, t);
    }
  }

  LumaFrame? _toLuma(CameraImage img, int t) {
    if (img.planes.isEmpty) return null;
    final p = img.planes.first;
    final bgra = img.format.group == ImageFormatGroup.bgra8888;
    return LumaFrame.fromPlane(
      bytes: p.bytes,
      srcWidth: img.width,
      srcHeight: img.height,
      rowStride: p.bytesPerRow,
      pixelStride: bgra ? 4 : (p.bytesPerPixel ?? 1),
      bgra: bgra,
      timestampMs: t,
    );
  }

  Future<void> _probeFace(CameraImage img, int t) async {
    _faceBusy = true;
    try {
      final r = await _faceProbe.analyzeFrame(img, _rotation());
      if (_disposed) return;
      final eye = _faceProbe.lastEyeOpenness;
      if (eye != null) _motion.addEyeSample(t, eye);
      if (r.babyPresent != _state.faceVisible) {
        _set(_state.copyWith(faceVisible: r.babyPresent));
      }
    } catch (e) {
      debugPrint('[BoaCtrl] face probe error: $e');
    } finally {
      _faceBusy = false;
    }
  }

  InputImageRotation _rotation() {
    switch (_camera?.description.sensorOrientation ?? 0) {
      case 90:  return InputImageRotation.rotation90deg;
      case 180: return InputImageRotation.rotation180deg;
      case 270: return InputImageRotation.rotation270deg;
      default:  return InputImageRotation.rotation0deg;
    }
  }

  void _publishLive(MotionSample sample, bool moving, int t) {
    final BoaSceneStatus scene;
    if (moving) {
      scene = BoaSceneStatus.unstable;
    } else if (sample.brightness < 35) {
      scene = BoaSceneStatus.tooDark;
    } else if (sample.contrast < 6) {
      scene = BoaSceneStatus.noContent;
    } else {
      scene = BoaSceneStatus.ok;
    }

    final onset = _onsetMs;
    final base = _motion.baselineBefore(onset ?? t);
    final history = _motion.history;
    final from = t - LiveMotionSnapshot.span;
    final visible = history.where((s) => s.tMs >= from).toList(growable: false);

    _set(_state.copyWith(
      sceneStatus: scene,
      aiAvailable: true,
      liveMotion: LiveMotionSnapshot(
        samples: visible,
        nowMs: t,
        threshold: base?.threshold(BoaMotionEngine.zOn),
        stimulusStartMs: onset,
        stimulusEndMs: onset == null ? null : onset + stimulusMs,
        analysisEndMs: onset == null ? null : onset + stimulusMs + analysisPostMs,
      ),
      recordingMs: _recorder.isRecording ? _recorder.elapsedMs(t) : _state.recordingMs,
    ));
  }

  // ══════════════════════════════════════════════════════════════════════════
  // The person's actions
  // ══════════════════════════════════════════════════════════════════════════

  /// The person confirms the infant is inside the framing guide.
  void confirmInfantFramed([bool value = true]) {
    _set(_state.copyWith(infantFramed: value, statusOverride: null));
    // Get ready now, so pressing a level plays its sound at once.
    if (value) unawaited(_prepareForSounds());
  }

  Future<void>? _preparing;

  /// Starts the session video (with consent) and sets the media volume to
  /// maximum. Safe to call repeatedly; concurrent calls share one run.
  Future<void> _prepareForSounds() {
    final running = _preparing;
    if (running != null) return running;
    final f = _doPrepareForSounds();
    _preparing = f;
    f.whenComplete(() {
      if (identical(_preparing, f)) _preparing = null;
    });
    return f;
  }

  Future<void> _doPrepareForSounds() async {
    if (_disposed) return;
    if (_videoConsent && _state.isCameraInitialized && !_recorder.isRecording &&
        _state.localVideoPath == null) {
      await _startSessionRecording();
    }
    if (!_volumeMaxed) {
      _volumeMaxed = await BoaNativeBridge.maximizeMediaVolume();
    }
  }

  /// Kept for older call sites.
  void setManualPresenceOverride(bool value) => confirmInfantFramed(value);

  /// Chooses the sound the level buttons play: the tone or the voice.
  void selectSound(BoaFrequency sound) {
    if (_state.isTrialInProgress) return;
    _set(_state.copyWith(currentFrequency: sound));
  }

  Future<void> toggleCamera() async {
    if (_recorder.isRecording || _state.isTrialInProgress) return;
    final dir = _state.lensDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    _motion.reset();
    _set(_state.copyWith(lensDirection: dir, isCameraInitialized: false));
    await _initializeCamera();
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Trials — the person presses the 70, 45 or 90 dB button
  // ══════════════════════════════════════════════════════════════════════════

  /// Plays the selected sound at [level] for 3 s and watches the baby.
  ///
  /// The sound starts at once: the baseline is the 3 s of video BEFORE the
  /// press (the settle pause after every sound guarantees them). When the
  /// sound ends, the camera's answer is recorded; the person can change it.
  /// If the camera cannot tell, the person answers.
  Future<void> playLevel(BoaDbLevel level) async {
    if (_disposed || !_state.canPlay) return;
    final token = ++_trialToken;
    _cancelTrialTimers();
    final sound = _state.currentFrequency;

    // Set synchronously so a double tap cannot start a second sound.
    _set(_state.copyWith(
      phase: BoaTestPhase.playing,
      currentDbLevel: level,
      playbackProgress: 0,
      trialNumber: _state.trialNumber + 1,
      currentAnalysis: null,
      statusOverride: null,
      errorMessage: null,
      needsAnswer: false,
      isCatchTrial: false,
    ));

    // Normally already done when the framing was confirmed.
    await _prepareForSounds();
    if (_disposed || token != _trialToken) return;

    _onsetNoise = _noise.level;
    _noise.freeze(true); // the microphone would measure the sound itself
    _unfreezeNoiseTimer?.cancel();
    void markOnset() {
      // When playback actually started, so latencies exclude start-up time.
      final t = _now;
      _onsetMs = t;
      _onsetVideoOffsetMs = _recorder.offsetOf(t);
    }
    markOnset(); // provisional; refined by the player's onStarted callback
    _startProgressTimer(token);

    var played = false;
    try {
      played = await _audio.playStimulus(sound, level, onStarted: () {
        if (token == _trialToken) markOnset();
      });
    } catch (e) {
      debugPrint('[BoaCtrl] audio error: $e');
    }
    if (_disposed || token != _trialToken) return;
    _progressTimer?.cancel();
    _unfreezeNoiseTimer = Timer(const Duration(seconds: 1), () => _noise.freeze(false));

    if (!played) {
      // No sound came out: never record this as "no reaction".
      _onsetMs = null;
      _set(_state.copyWith(
        phase: BoaTestPhase.idle,
        playbackProgress: 0,
        statusOverride: 'btSoundFailed',
      ));
      return;
    }

    _set(_state.copyWith(
      phase: BoaTestPhase.awaitingResponse,
      playbackProgress: 1,
      isAnalyzing: true,
    ));

    // +200 ms: camera frames reach the motion engine slightly late, so the
    // last frames of the 3 seconds are in before the analysis.
    final analysisAt = (_onsetMs ?? _now) + stimulusMs + analysisPostMs;
    _analysisTimer = Timer(Duration(milliseconds: max(0, analysisAt + 200 - _now)), () {
      if (_disposed || token != _trialToken) return;
      final a = _runAnalysis();
      if (a != null && a.verdict != BoaAiVerdict.inconclusive) {
        recordResponse(a.verdict.suggestedResponse, decidedBy: BoaDecider.app);
      } else {
        // The camera could not tell: the person answers.
        _set(_state.copyWith(needsAnswer: true));
      }
    });
  }

  void _startProgressTimer(int token) {
    _progressTimer?.cancel();
    final start = _now;
    _progressTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (_disposed || token != _trialToken) {
        timer.cancel();
        return;
      }
      final p = ((_now - start) / stimulusMs).clamp(0.0, 1.0);
      _set(_state.copyWith(playbackProgress: p));
      if (p >= 1) timer.cancel();
    });
  }

  BoaTrialAnalysis? _runAnalysis() {
    final onset = _onsetMs;
    if (onset == null) return null;
    final analysis = _state.aiAvailable
        ? _motion.analyzeTrial(
            onsetMs: onset, stimulusMs: stimulusMs, postMs: analysisPostMs)
        : null;
    _set(_state.copyWith(currentAnalysis: analysis, isAnalyzing: false));
    return analysis;
  }

  /// Records the answer for the sound just played: the camera's
  /// ([decidedBy] = app) or the person's.
  void recordResponse(BoaResponse response, {BoaDecider decidedBy = BoaDecider.observer}) {
    if (_disposed || !_state.canRespond || _onsetMs == null) return;
    _trialToken++; // stop timers belonging to this trial
    _cancelTrialTimers();
    _audio.stop();
    _noise.freeze(false);

    // If the answer came before the 3 s were over, the analysis is attached
    // once they are — every trial is analysed over the same window.
    final onsetMs = _onsetMs!;
    final windowEnd = onsetMs + stimulusMs + analysisPostMs;
    final analysisReady = _state.currentAnalysis != null || _now >= windowEnd;
    final analysis = _state.currentAnalysis ?? (analysisReady ? _runAnalysis() : null);

    final trial = BoaTrial(
      dbLevel: _state.currentDbLevel,
      frequency: _state.currentFrequency,
      decidedBy: decidedBy,
      response: response,
      timestamp: DateTime.now(),
      aiConfidence: analysis?.confidence ?? 0,
      aiDetection: _detectionTypeOf(analysis),
      noiseDb: _onsetNoise ?? 0,
      reliability: _trialReliability(response, analysis, false, _onsetNoise),
      cvExplanation: analysis?.reason,
      analysis: analysis,
      videoOffsetMs: _onsetVideoOffsetMs,
    );
    final trials = [..._state.trials, trial];
    _onsetMs = null;
    _lastWindowEnd = windowEnd;
    if (!analysisReady && _state.aiAvailable) {
      _scheduleDeferredAnalysis(trials.length - 1, onsetMs, windowEnd);
    }
    _afterAnswer(trials);
  }

  /// The person corrects the last answer (e.g. the camera missed a reaction).
  void changeLastAnswer(BoaResponse response) {
    if (_disposed || _state.trials.isEmpty || _state.isTrialInProgress) return;
    final trials = [..._state.trials];
    final last = trials.last;
    trials[trials.length - 1] = last.copyWith(
      response: response,
      decidedBy: BoaDecider.observer,
      reliability: _trialReliability(response, last.analysis, last.isCatchTrial,
          last.noiseDb > 0 ? last.noiseDb : null),
    );
    _afterAnswer(trials, settle: false);
  }

  /// Everything that follows from the answers so far: the suggested next
  /// sound is pre-selected, hints are shown, and the baby gets a short pause
  /// before the next sound.
  void _afterAnswer(List<BoaTrial> trials, {bool settle = true}) {
    final next = BoaProtocol.next(BoaProtocol.summarize(trials));
    final last = trials.last;
    var noReactionRun = 0;
    for (final t in trials.reversed) {
      if (t.isCatchTrial) continue;
      if (t.response != BoaResponse.noResponse) break;
      noReactionRun++;
    }
    String? status;
    if (next != null &&
        next.$2 == BoaFrequency.voice &&
        next.$1 == last.dbLevel &&
        last.frequency != BoaFrequency.voice) {
      status = 'btVoiceSelected'; // no reaction to the tone: the voice next
    } else if (noReactionRun >= 3) {
      status = 'btHabitHint';
    }
    _set(_state.copyWith(
      trials: trials,
      phase: BoaTestPhase.idle,
      currentFrequency: next?.$2 ?? _state.currentFrequency,
      testReliability: _overallReliability(trials),
      habituationCount: noReactionRun,
      statusOverride: status,
      isAnalyzing: false,
      needsAnswer: false,
    ));
    if (settle) _startSettle();
  }

  /// A short pause after every sound: the baby settles, and these seconds
  /// become the next sound's quiet baseline.
  void _startSettle() {
    _settleTimer?.cancel();
    var left = settleSeconds;
    _set(_state.copyWith(settleSecondsLeft: left));
    _settleTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      left--;
      _set(_state.copyWith(settleSecondsLeft: max(0, left)));
      if (left <= 0) timer.cancel();
    });
  }

  /// Ends the test with the result the answers give (see [BoaProtocol]).
  /// Returns false while the answers do not decide it yet.
  bool finishTest() {
    if (_disposed || _state.isTrialInProgress) return false;
    final outcome = BoaProtocol.outcome(BoaProtocol.summarize(_state.trials));
    if (outcome == null) return false;
    _trialToken++;
    _cancelTrialTimers();
    _settleTimer?.cancel();
    _set(_state.copyWith(
      outcome: outcome,
      phase: BoaTestPhase.finalizing,
      settleSecondsLeft: 0,
      statusOverride: null,
    ));
    _finishing = _finalizeSession(_lastWindowEnd ?? _now);
    return true;
  }

  void _scheduleDeferredAnalysis(int index, int onsetMs, int windowEnd) {
    _deferredAnalysisTimer?.cancel();
    void apply() {
      _pendingDeferred = null;
      if (_disposed || index >= _state.trials.length) return;
      final a = _motion.analyzeTrial(
          onsetMs: onsetMs, stimulusMs: stimulusMs, postMs: analysisPostMs);
      final trials = [..._state.trials];
      final t = trials[index];
      trials[index] = t.copyWithAnalysis(
        analysis: a,
        aiDetection: _detectionTypeOf(a),
        reliability: _trialReliability(t.response, a, t.isCatchTrial,
            t.noiseDb > 0 ? t.noiseDb : null),
      );
      _set(_state.copyWith(trials: trials, testReliability: _overallReliability(trials)));
    }

    _pendingDeferred = apply;
    _deferredAnalysisTimer =
        Timer(Duration(milliseconds: max(0, windowEnd + 100 - _now)), apply);
  }

  /// The test is finished. Keep the camera and recording running until the
  /// last sound's window has elapsed (so the video contains it), then close
  /// the video and show the result.
  Future<void> _finalizeSession(int lastWindowEnd) async {
    final token = _trialToken;
    final waitMs = lastWindowEnd + 300 - _now;
    if (waitMs > 0) await Future.delayed(Duration(milliseconds: waitMs));
    if (_disposed || token != _trialToken) return; // reset/closed meanwhile
    _deferredAnalysisTimer?.cancel();
    _pendingDeferred?.call();
    await _finishSession();
    if (_disposed || token != _trialToken) return;
    _set(_state.copyWith(phase: BoaTestPhase.complete));
  }

  AiDetectionType _detectionTypeOf(BoaTrialAnalysis? a) {
    if (a == null || a.verdict != BoaAiVerdict.response) return AiDetectionType.none;
    switch (a.responseType) {
      case BoaResponseType.startle:      return AiDetectionType.moroReflex;
      case BoaResponseType.bodyMovement: return AiDetectionType.bodyMovement;
      case BoaResponseType.stilling:     return AiDetectionType.freezing;
      case BoaResponseType.eyeOpening:   return AiDetectionType.eyeBlink;
      case BoaResponseType.none:         return AiDetectionType.none;
    }
  }

  // ── Reliability ────────────────────────────────────────────────────────────

  double _trialReliability(
      BoaResponse r, BoaTrialAnalysis? a, bool isCatch, double? noise) {
    var score = 1.0;
    if (noise != null) {
      if (noise > 50) score -= 0.2;
      if (noise > 60) score -= 0.3;
    }
    if (a != null) {
      if (a.verdict == BoaAiVerdict.inconclusive) score -= 0.2;
      score -= 0.3 * a.artifactFraction;
    }
    if (isCatch && r == BoaResponse.responseDetected) score = 0;
    return score.clamp(0.0, 1.0);
  }

  double _overallReliability(List<BoaTrial> trials) {
    if (trials.isEmpty) return 1;
    return (trials.map((t) => t.reliability).reduce((a, b) => a + b) / trials.length)
        .clamp(0.0, 1.0);
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Session recording
  // ══════════════════════════════════════════════════════════════════════════

  Future<void> _startSessionRecording() async {
    final cam = _camera;
    if (cam == null) return;
    // Wait briefly for a frame so the encoder knows the stream geometry.
    for (var i = 0; i < 10 && _lastFrame == null; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    final path = await BoaSessionRecorder.newSessionPath(_childKey ?? 'unassigned');
    final ok = await _recorder.start(
      camera: cam,
      path: path,
      nowMs: _now,
      sampleFrame: _lastFrame,
      rotation: cam.description.sensorOrientation,
      onFrame: _onFrame,
    );
    _set(_state.copyWith(
      isSessionRecording: ok,
      recordingMs: 0,
      videoError: ok ? null : 'btVideoStartFailed',
    ));
    _recTicker?.cancel();
    if (ok) {
      _recTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_recorder.isRecording) {
          _set(_state.copyWith(recordingMs: _recorder.elapsedMs(_now)));
        }
      });
    }
  }

  Future<void> _stopSessionRecording({required bool discard}) async {
    _recTicker?.cancel();
    if (!_recorder.isRecording) return;
    final r = await _recorder.stop(nowMs: _now, discard: discard);
    if (discard) {
      _set(_state.copyWith(isSessionRecording: false, recordingMs: 0));
      return;
    }
    _set(_state.copyWith(
      isSessionRecording: false,
      localVideoPath: r.path,
      videoDurationMs: r.durationMs,
      videoError: r.error,
    ));
    // iOS: plugin recording consumed the stream — resume analysis stream.
    final cam = _camera;
    if (cam != null && !Platform.isAndroid && !cam.value.isStreamingImages) {
      try { await cam.startImageStream(_onFrame); } catch (_) {}
    }
  }

  Future<void> _finishSession() async {
    await _stopSessionRecording(discard: false);
    await _restoreVolume();
  }

  Future<void> _restoreVolume() async {
    if (_volumeMaxed) {
      await BoaNativeBridge.restoreMediaVolume();
      _volumeMaxed = false;
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Submit
  // ══════════════════════════════════════════════════════════════════════════

  static String screeningResultFor(BoaOutcome o) {
    switch (o) {
      case BoaOutcome.favorableHearingResponse: return 'pass';
      case BoaOutcome.monitor:                  return 'monitor';
      case BoaOutcome.suspectedHearingLoss:     return 'refer';
    }
  }

  static int _freqHz(BoaFrequency f) {
    switch (f) {
      case BoaFrequency.freq1kHz:       return 1000;
      case BoaFrequency.freq3kHz:       return 3000;
      case BoaFrequency.broadbandNoise: return 0;
      case BoaFrequency.warbleTone:     return 1000;
      case BoaFrequency.voice:          return 0; // speech; see BoaTrialData.stimulus
    }
  }

  /// The ID this test session is saved under. It is fixed for the whole
  /// session, so a PDF shared from the result screen and the copy stored for
  /// the doctor carry the same report number, and a retried save never
  /// creates a duplicate screening.
  String get sessionScreeningId => _sessionScreeningId ??= const Uuid().v4();
  String? _sessionScreeningId;

  /// Saves the result. [buildReport] creates the clinical PDF from the saved
  /// record; it is stored in Firebase with the session video. A report that
  /// cannot be built never blocks saving the result.
  Future<BoaSubmitResult> submitResult({
    required String childId,
    required String conductedBy,
    String? clipPath,
    Uint8List? pdfBytes,
    Future<Uint8List> Function(Screening screening)? buildReport,
  }) async {
    final outcome = _state.outcome;
    if (outcome == null) {
      return const BoaSubmitResult(saved: false, error: 'btSubmitIncomplete');
    }
    if (firestoreService == null) {
      return const BoaSubmitResult(saved: false, error: 'btSubmitNoDb');
    }
    if (childId.isEmpty) {
      return const BoaSubmitResult(saved: false, error: 'btSubmitNoChild');
    }
    try {
      await _finishing; // video file is finalised before we upload it
      if (_recorder.isRecording) await _stopSessionRecording(discard: false);

      final screeningId = sessionScreeningId;
      final videoPath = _state.localVideoPath;

      final trials = _state.trials.map((t) {
        final a = t.analysis;
        return BoaTrialData(
          dbLevel: t.dbLevel.value,
          freqHz: _freqHz(t.frequency),
          stimulus: t.frequency == BoaFrequency.voice ? 'v' : 't',
          decidedBy: t.decidedBy.code,
          response: t.response == BoaResponse.responseDetected
              ? 'y'
              : (t.response == BoaResponse.noResponse ? 'n' : 'u'),
          isCatch: t.isCatchTrial,
          aiConf: double.parse(t.aiConfidence.toStringAsFixed(3)),
          aiType: a?.responseType.name ?? 'none',
          latencyMs: a?.latencyMs ?? 0,
          aiVerdict: a?.verdict.code,
          peakZ: a == null ? null : double.parse(a.peakZ.toStringAsFixed(2)),
          artifactFraction: a == null ? null : double.parse(a.artifactFraction.toStringAsFixed(2)),
          videoOffsetMs: t.videoOffsetMs,
          noiseDb: t.noiseDb > 0 ? double.parse(t.noiseDb.toStringAsFixed(1)) : null,
          trace: a?.trace,
        );
      }).toList();

      final noiseVals = _state.trials.map((t) => t.noiseDb).where((n) => n > 0).toList();
      final screening = Screening(
        screeningId: screeningId,
        childId: childId,
        conductedBy: conductedBy,
        type: 'boa',
        result: screeningResultFor(outcome),
        date: DateTime.now(),
        boaOutcome: outcome.name,
        boaNoiseDb: noiseVals.isEmpty
            ? null
            : noiseVals.reduce((a, b) => a + b) / noiseVals.length,
        boaTrials: trials,
        boaVideoDurationMs: _state.videoDurationMs,
        boaAiAgreement: _state.aiAgreement,
        boaAiModel: 'motion-v1',
        boaReliability: _state.testReliability,
        boaVideoConsent: _videoConsent,
        clipPath: clipPath ?? _state.localVideoPath,
      );

      // The clinical PDF report, built from exactly what is saved.
      Uint8List? report = pdfBytes;
      if (report == null && buildReport != null) {
        try {
          report = await buildReport(screening);
        } catch (e) {
          debugPrint('[BoaCtrl] report PDF could not be built: $e');
        }
      }

      final write = await firestoreService!.submitScreeningWithStatus(screening);
      _videoSubmitted = true;

      final queue = uploadQueue;
      if (queue != null) {
        // Report and session video (10–40 MB) upload in the BACKGROUND through
        // the persistent queue, so a slow rural connection never blocks the
        // worker; they follow automatically after time offline.
        if (videoPath != null || report != null) {
          await queue.enqueue(screeningId: screeningId, videoPath: videoPath, pdfBytes: report);
          unawaited(queue.processPending());
        }
        if (!write.acknowledged) {
          return const BoaSubmitResult(saved: true, warning: 'btSavedOfflineAll');
        }
        return BoaSubmitResult(
          saved: true,
          info: videoPath != null ? 'btSavedUploadingVideo' : 'btSavedUploading',
        );
      }

      // No queue available: upload now and link the files to the screening.
      final upload = await firestoreService!.uploadScreeningMedia(
        screeningId,
        videoPath: videoPath,
        pdfBytes: report,
      );
      if (upload.videoUrl != null || upload.pdfUrl != null) {
        await firestoreService!.attachScreeningMedia(screeningId,
            videoUrl: upload.videoUrl, pdfUrl: upload.pdfUrl);
      }
      if (!write.acknowledged) {
        return const BoaSubmitResult(saved: true, warning: 'btSavedOffline');
      }
      if (upload.pdfError != null || report == null) {
        return const BoaSubmitResult(saved: true, warning: 'btSavedNoPdf');
      }
      if (upload.videoError != null) {
        return const BoaSubmitResult(saved: true, warning: 'btSavedNoVideo');
      }
      return const BoaSubmitResult(saved: true);
    } catch (e) {
      debugPrint('[BoaCtrl] submitResult error: $e');
      return const BoaSubmitResult(saved: false, error: 'btSaveFailed');
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Reset / release
  // ══════════════════════════════════════════════════════════════════════════

  /// Clears the session (trials, outcome, recording). The camera, if open,
  /// stays open so a new test can start immediately.
  Future<void> reset() async {
    _trialToken++;
    _cancelTrialTimers();
    _settleTimer?.cancel();
    _deferredAnalysisTimer?.cancel();
    _pendingDeferred = null;
    _finishing = null;
    _lastWindowEnd = null;
    await _audio.stop();
    await _stopSessionRecording(discard: true);
    await _discardUnsubmittedVideo();
    await _restoreVolume();
    _resetSessionState();
  }

  void _resetSessionState() {
    _sessionScreeningId = null; // the next test is a new screening
    _motion.reset();
    _onsetMs = null;
    _videoSubmitted = false;
    _set(BoaState(
      phase: _camera != null ? BoaTestPhase.infantDetection : BoaTestPhase.idle,
      isCameraInitialized: _camera?.value.isInitialized ?? false,
      lensDirection: _state.lensDirection,
      noiseLevel: _state.noiseLevel,
      noiseError: _state.noiseError,
    ));
  }

  /// A video of a test that was never submitted is not kept (privacy).
  Future<void> _discardUnsubmittedVideo() async {
    final p = _state.localVideoPath;
    if (p != null && !_videoSubmitted) {
      try { await File(p).delete(); } catch (_) {}
    }
  }

  /// Releases camera, microphone and sensors when the test screen closes.
  /// Completed results stay available for the result screen; an unfinished
  /// session recording is discarded.
  Future<void> releaseResources() async {
    // Let a completing session close its video file properly first.
    if (_state.phase == BoaTestPhase.finalizing) await _finishing;
    _trialToken++;
    _cancelTrialTimers();
    await _audio.stop();
    if (_recorder.isRecording) {
      await _stopSessionRecording(discard: !_state.isComplete);
    }
    await _restoreVolume();
    await _noise.stop();
    await _gyroSub?.cancel();
    _gyroSub = null;
    await _disposeCamera();
    if (!_state.isComplete && _state.isTrialInProgress) {
      _onsetMs = null;
      _set(_state.copyWith(phase: BoaTestPhase.idle));
    }
    _set(_state.copyWith(isCameraInitialized: false, aiAvailable: false));
  }

  Future<void> onAppPaused() async {
    if (_state.isTrialInProgress && _state.phase != BoaTestPhase.finalizing) {
      _trialToken++;
      _cancelTrialTimers();
      _onsetMs = null;
      _set(_state.copyWith(
        phase: BoaTestPhase.idle,
        isAnalyzing: false,
        statusOverride: 'btInterrupted',
        needsAnswer: false,
      ));
    }
    await _audio.stop();
    if (!Platform.isAndroid && _recorder.isRecording) {
      // iOS cannot resume an interrupted recording — keep what we have.
      await _stopSessionRecording(discard: false);
    }
    await _noise.stop();
    await _disposeCamera();
    _set(_state.copyWith(isCameraInitialized: false));
  }

  Future<void> onAppResumed() async {
    if (_disposed) return;
    _startNoiseMeter();
    _startGyro();
    if (_camera == null) {
      // Android: the native encoder stays open and continues the same file.
      await _initializeCamera();
    }
  }

  void _cancelTrialTimers() {
    _progressTimer?.cancel();
    _analysisTimer?.cancel();
  }

  void _set(BoaState s) {
    _state = s;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _trialToken++;
    _cancelTrialTimers();
    _settleTimer?.cancel();
    _recTicker?.cancel();
    _unfreezeNoiseTimer?.cancel();
    _deferredAnalysisTimer?.cancel();
    _gyroSub?.cancel();
    _noise.stop();
    if (_recorder.isRecording) _recorder.stop(nowMs: _now, discard: true);
    _restoreVolume();
    _audio.dispose();
    _faceProbe.dispose();
    final cam = _camera;
    _camera = null;
    if (cam != null) {
      cam.stopImageStream().catchError((_) {}).whenComplete(cam.dispose);
    }
    super.dispose();
  }
}
