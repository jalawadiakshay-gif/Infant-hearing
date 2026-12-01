import 'package:camera/camera.dart';
import '../../domain/boa_models.dart';
import '../../domain/boa_protocol.dart';
import '../../services/motion/boa_motion_engine.dart';

/// Camera scene suitability for motion analysis.
enum BoaSceneStatus {
  unknown,
  ok,
  tooDark,
  noContent, // lens covered / blank scene
  unstable;  // phone is moving

  String get label {
    switch (this) {
      case BoaSceneStatus.unknown:   return 'Checking camera…';
      case BoaSceneStatus.ok:        return 'Camera view OK';
      case BoaSceneStatus.tooDark:   return 'Too dark';
      case BoaSceneStatus.noContent: return 'Lens covered?';
      case BoaSceneStatus.unstable:  return 'Phone moving';
    }
  }
}

/// Snapshot of recent motion for the live movement meter.
class LiveMotionSnapshot {
  final List<MotionSample> samples;
  final int nowMs;
  final double? threshold;
  final int? stimulusStartMs;
  final int? stimulusEndMs;
  final int? analysisEndMs;

  const LiveMotionSnapshot({
    this.samples = const [],
    this.nowMs = 0,
    this.threshold,
    this.stimulusStartMs,
    this.stimulusEndMs,
    this.analysisEndMs,
  });

  static const span = 8000; // ms of history kept for the meter

  /// Latest movement relative to the reaction threshold (1.0 = threshold),
  /// or null before the camera has a baseline.
  double? get level {
    final t = threshold;
    if (t == null || t <= 0 || samples.isEmpty) return null;
    final s = samples.last;
    if (!s.usable) return null;
    return s.energy / t;
  }
}

const _unset = Object();

/// Immutable snapshot of the BOA test at any point in time.
class BoaState {
  final BoaTestPhase phase;

  /// Level of the sound playing now (or played last).
  final BoaDbLevel currentDbLevel;

  /// The sound the level buttons play: the tone or the voice.
  final BoaFrequency currentFrequency;
  final List<BoaTrial> trials;
  final double playbackProgress;
  final BoaOutcome? outcome;
  final String? errorMessage;

  // ── Camera / scene ─────────────────────────────────────────────────────────
  final bool isCameraInitialized;
  final CameraLensDirection lensDirection;
  final BoaSceneStatus sceneStatus;
  final bool faceVisible;

  /// Analysis frames are actually arriving from the camera.
  final bool aiAvailable;

  /// The person confirmed the infant is inside the framing guide.
  final bool infantFramed;

  // ── Trial flow ─────────────────────────────────────────────────────────────
  final bool isCatchTrial;

  /// No reaction to this many sounds in a row (a hint to check the baby).
  final int habituationCount;
  final int trialNumber;
  final String? statusOverride;

  /// Seconds before the next sound may play (the baby settles; this quiet
  /// time is also the next sound's baseline).
  final int settleSecondsLeft;

  /// The camera could not tell — the person must answer.
  final bool needsAnswer;

  /// Analysis of the sound just played.
  final BoaTrialAnalysis? currentAnalysis;
  final bool isAnalyzing;

  final LiveMotionSnapshot liveMotion;

  // ── Environment ────────────────────────────────────────────────────────────
  /// Estimated ambient noise (dB SPL); null when the meter is unavailable.
  final double? noiseLevel;
  final String? noiseError;
  final double testReliability;

  // ── Session recording ──────────────────────────────────────────────────────
  final bool isSessionRecording;
  final int recordingMs;
  final String? localVideoPath;
  final int? videoDurationMs;
  final String? videoError;

  const BoaState({
    this.phase = BoaTestPhase.idle,
    this.currentDbLevel = BoaDbLevel.db70,
    this.currentFrequency = BoaFrequency.freq1kHz,
    this.trials = const [],
    this.playbackProgress = 0.0,
    this.outcome,
    this.errorMessage,
    this.isCameraInitialized = false,
    this.lensDirection = CameraLensDirection.back,
    this.sceneStatus = BoaSceneStatus.unknown,
    this.faceVisible = false,
    this.aiAvailable = false,
    this.infantFramed = false,
    this.isCatchTrial = false,
    this.habituationCount = 0,
    this.trialNumber = 0,
    this.statusOverride,
    this.settleSecondsLeft = 0,
    this.needsAnswer = false,
    this.currentAnalysis,
    this.isAnalyzing = false,
    this.liveMotion = const LiveMotionSnapshot(),
    this.noiseLevel,
    this.noiseError,
    this.testReliability = 1.0,
    this.isSessionRecording = false,
    this.recordingMs = 0,
    this.localVideoPath,
    this.videoDurationMs,
    this.videoError,
  });

  /// Nullable fields accept an explicit `null` (to clear) via the sentinel.
  BoaState copyWith({
    BoaTestPhase? phase,
    BoaDbLevel? currentDbLevel,
    BoaFrequency? currentFrequency,
    List<BoaTrial>? trials,
    double? playbackProgress,
    Object? outcome = _unset,
    Object? errorMessage = _unset,
    bool? isCameraInitialized,
    CameraLensDirection? lensDirection,
    BoaSceneStatus? sceneStatus,
    bool? faceVisible,
    bool? aiAvailable,
    bool? infantFramed,
    bool? isCatchTrial,
    int? habituationCount,
    int? trialNumber,
    Object? statusOverride = _unset,
    int? settleSecondsLeft,
    bool? needsAnswer,
    Object? currentAnalysis = _unset,
    bool? isAnalyzing,
    LiveMotionSnapshot? liveMotion,
    Object? noiseLevel = _unset,
    Object? noiseError = _unset,
    double? testReliability,
    bool? isSessionRecording,
    int? recordingMs,
    Object? localVideoPath = _unset,
    Object? videoDurationMs = _unset,
    Object? videoError = _unset,
  }) {
    T? pick<T>(Object? v, T? current) => identical(v, _unset) ? current : v as T?;
    return BoaState(
      phase: phase ?? this.phase,
      currentDbLevel: currentDbLevel ?? this.currentDbLevel,
      currentFrequency: currentFrequency ?? this.currentFrequency,
      trials: trials ?? this.trials,
      playbackProgress: playbackProgress ?? this.playbackProgress,
      outcome: pick<BoaOutcome>(outcome, this.outcome),
      errorMessage: pick<String>(errorMessage, this.errorMessage),
      isCameraInitialized: isCameraInitialized ?? this.isCameraInitialized,
      lensDirection: lensDirection ?? this.lensDirection,
      sceneStatus: sceneStatus ?? this.sceneStatus,
      faceVisible: faceVisible ?? this.faceVisible,
      aiAvailable: aiAvailable ?? this.aiAvailable,
      infantFramed: infantFramed ?? this.infantFramed,
      isCatchTrial: isCatchTrial ?? this.isCatchTrial,
      habituationCount: habituationCount ?? this.habituationCount,
      trialNumber: trialNumber ?? this.trialNumber,
      statusOverride: pick<String>(statusOverride, this.statusOverride),
      settleSecondsLeft: settleSecondsLeft ?? this.settleSecondsLeft,
      needsAnswer: needsAnswer ?? this.needsAnswer,
      currentAnalysis: pick<BoaTrialAnalysis>(currentAnalysis, this.currentAnalysis),
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      liveMotion: liveMotion ?? this.liveMotion,
      noiseLevel: pick<double>(noiseLevel, this.noiseLevel),
      noiseError: pick<String>(noiseError, this.noiseError),
      testReliability: testReliability ?? this.testReliability,
      isSessionRecording: isSessionRecording ?? this.isSessionRecording,
      recordingMs: recordingMs ?? this.recordingMs,
      localVideoPath: pick<String>(localVideoPath, this.localVideoPath),
      videoDurationMs: pick<int>(videoDurationMs, this.videoDurationMs),
      videoError: pick<String>(videoError, this.videoError),
    );
  }

  // ── Computed convenience getters ───────────────────────────────────────────

  bool get canRespond =>
      phase == BoaTestPhase.awaitingResponse || phase == BoaTestPhase.playing ||
      phase == BoaTestPhase.catchTrial;

  bool get isReadyPhase =>
      phase == BoaTestPhase.idle || phase == BoaTestPhase.infantDetection;

  /// A level button may be pressed now.
  bool get canPlay =>
      isReadyPhase && isCameraInitialized && infantFramed && settleSecondsLeft == 0 && outcome == null;

  bool get isComplete => phase == BoaTestPhase.complete;

  bool get isPlaying =>
      phase == BoaTestPhase.playing || phase == BoaTestPhase.catchTrial;

  bool get isTrialInProgress =>
      phase == BoaTestPhase.baselineLearning || isPlaying ||
      phase == BoaTestPhase.awaitingResponse || phase == BoaTestPhase.finalizing;

  /// Latest answers per level (tone and voice).
  Map<BoaDbLevel, BoaLevelSummary> get levels => BoaProtocol.summarize(trials);

  /// The result the answers give so far (null: play more sounds).
  BoaOutcome? get readyOutcome => BoaProtocol.outcome(levels);

  /// Suggested next level and sound (null when the result is ready).
  (BoaDbLevel, BoaFrequency)? get suggestion => BoaProtocol.next(levels);

  int get totalClinicalTrials => trials.where((t) => !t.isCatchTrial).length;
  int get catchTrialCount => trials.where((t) => t.isCatchTrial).length;
  int get falsePositiveCount =>
      trials.where((t) => t.isCatchTrial && t.response == BoaResponse.responseDetected).length;

  /// Observer–AI agreement over trials where both gave a definite answer.
  double? get aiAgreement {
    final judged = trials.map((t) => t.aiAgrees).whereType<bool>().toList();
    if (judged.isEmpty) return null;
    return judged.where((a) => a).length / judged.length;
  }

  BoaNoiseStatus? get noiseStatus {
    final n = noiseLevel;
    if (n == null) return null;
    if (n < 40) return BoaNoiseStatus.ideal;
    if (n < 50) return BoaNoiseStatus.acceptable;
    if (n < 60) return BoaNoiseStatus.noisy;
    return BoaNoiseStatus.invalid;
  }
}

/// Quality level of the (auxiliary) face pipeline.
enum CvFrameQuality {
  unknown,
  poor,
  marginal,
  good,
}
