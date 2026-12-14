import 'package:flutter/material.dart';

/// BOA Domain Models
/// Based on JNMC-specified adaptive dB protocol (70 → 45/90 dB HL).

// ── Stimulus frequency options ────────────────────────────────────────────────
enum BoaFrequency {
  freq1kHz,
  freq3kHz,
  broadbandNoise,
  warbleTone,

  /// Spoken "ba ba ba" (3 s) — the speech stimulus played at the same level
  /// when the infant did not react to the tone.
  voice;

  String get label {
    switch (this) {
      case BoaFrequency.freq1kHz:       return '1 kHz warble';
      case BoaFrequency.freq3kHz:       return '3 kHz';
      case BoaFrequency.broadbandNoise: return 'Broadband Noise';
      case BoaFrequency.warbleTone:     return 'Warble Tone';
      case BoaFrequency.voice:          return 'Voice "ba ba ba"';
    }
  }
}

// ── Who decided a trial's answer ──────────────────────────────────────────────
enum BoaDecider {
  /// The person watching tapped the answer (or changed the camera's).
  observer,

  /// Recorded automatically from the camera's motion analysis of the 3-second
  /// sound, because nobody changed it.
  app;

  /// Compact code persisted in Firestore.
  String get code => this == BoaDecider.app ? 'a' : 'o';

  static BoaDecider fromCode(String? code) => code == 'a' ? BoaDecider.app : BoaDecider.observer;
}

// ── dB levels in the adaptive protocol ───────────────────────────────────────
enum BoaDbLevel {
  db70,
  db45,
  db90;

  int get value {
    switch (this) {
      case BoaDbLevel.db70: return 70;
      case BoaDbLevel.db45: return 45;
      case BoaDbLevel.db90: return 90;
    }
  }

  /// "70 dB": the app's test sound at that level. Not "dB HL": the sound files
  /// are exact relative to each other, but how loud a phone plays them has not
  /// been measured per phone model, so this is not a calibrated hearing level.
  String get label => '$value dB';

  String get clinicalNote {
    switch (this) {
      case BoaDbLevel.db70:
        return 'Initial stimulus. ~90% of infants with normal hearing respond at this level.';
      case BoaDbLevel.db45:
        return 'Reduced level. Response here indicates good hearing sensitivity.';
      case BoaDbLevel.db90:
        return 'Elevated stimulus. No response at this level is a strong indicator of hearing impairment.';
    }
  }

  /// Asset path for the WAV file of this level (25 and 20 dB apart, played at
  /// full media volume; not yet measured per phone model).
  String get assetPath {
    switch (this) {
      case BoaDbLevel.db45: return 'assets/audio/boa_45db.wav';
      case BoaDbLevel.db70: return 'assets/audio/boa_70db.wav';
      case BoaDbLevel.db90: return 'assets/audio/boa_90db.wav';
    }
  }
}

// ── Caregiver-observed response ───────────────────────────────────────────────
enum BoaResponse {
  responseDetected,
  noResponse,
  uncertain;

  String get label {
    switch (this) {
      case BoaResponse.responseDetected: return 'Response Detected';
      case BoaResponse.noResponse:       return 'No Response';
      case BoaResponse.uncertain:        return 'Uncertain';
    }
  }
}

// ── BOA test phases ───────────────────────────────────────────────────────────
enum BoaTestPhase {
  idle,
  checklist,
  noiseCheck,    // NEW: Real-time environmental analysis
  infantDetection,
  baselineLearning,
  calibration,   // Keep for compatibility
  playing,       // Stimulus actively playing
  awaitingResponse, // Stimulus done, observing
  catchTrial,    // Silent trial
  finalizing,    // Protocol done; finishing analysis + saving the video
  complete;
}

// ── Noise Floor Status ───────────────────────────────────────────────────────
enum BoaNoiseStatus {
  ideal,      // <35 dB
  acceptable, // 35-45 dB
  noisy,      // >45 dB (warning)
  invalid;    // >60 dB (test blocked)

  String get label {
    switch (this) {
      case BoaNoiseStatus.ideal: return 'Ideal Quiet';
      case BoaNoiseStatus.acceptable: return 'Acceptable';
      case BoaNoiseStatus.noisy: return 'Noisy Background';
      case BoaNoiseStatus.invalid: return 'Too Loud';
    }
  }

  Color get color {
    switch (this) {
      case BoaNoiseStatus.ideal: return Colors.green;
      case BoaNoiseStatus.acceptable: return Colors.blue;
      case BoaNoiseStatus.noisy: return Colors.orange;
      case BoaNoiseStatus.invalid: return Colors.red;
    }
  }
}

// ── Infant Age Groups for age-adaptive CV scoring ────────────────────────────
enum BoaInfantAgeGroup {
  neonatal,      // 0–3 months
  earlyInfant,   // 3–6 months
  olderInfant;   // 6–12 months

  static BoaInfantAgeGroup fromMonths(int months) {
    if (months <= 3) return BoaInfantAgeGroup.neonatal;
    if (months <= 6) return BoaInfantAgeGroup.earlyInfant;
    return BoaInfantAgeGroup.olderInfant;
  }

  String get label {
    switch (this) {
      case BoaInfantAgeGroup.neonatal:    return '0–3 months';
      case BoaInfantAgeGroup.earlyInfant: return '3–6 months';
      case BoaInfantAgeGroup.olderInfant: return '6–12 months';
    }
  }
}


// ── AI Detection Types ────────────────────────────────────────────────────────
enum AiDetectionType {
  none,
  babyDetected,
  noBabyDetected,
  eyeBlink,
  headTurn,
  moroReflex,
  bodyMovement,
  suckingChange,
  positionBaby,
  freezing,
  alerting,
  armExtension,
  cryChange;
}

// ── Response confidence classification ───────────────────────────────────────
enum ResponseStrength {
  none,
  weak,
  probable,
  strong;

  String get label {
    switch (this) {
      case ResponseStrength.none:     return 'No Reliable Response';
      case ResponseStrength.weak:     return 'Weak Response';
      case ResponseStrength.probable: return 'Probable Response';
      case ResponseStrength.strong:   return 'Strong Response';
    }
  }
}

// ── Final BOA outcome ─────────────────────────────────────────────────────────
enum BoaOutcome {
  favorableHearingResponse,
  monitor,
  suspectedHearingLoss;

  String get label {
    switch (this) {
      case BoaOutcome.favorableHearingResponse: return 'Favorable Hearing Response';
      case BoaOutcome.monitor:                  return 'Monitor';
      case BoaOutcome.suspectedHearingLoss:     return 'Suspected Hearing Loss';
    }
  }

  String get explanation {
    switch (this) {
      case BoaOutcome.favorableHearingResponse:
        return "The infant responded consistently to the app's 45 dB test sound, which suggests "
            'good hearing sensitivity. This is a favorable behavioral screening result.';
      case BoaOutcome.monitor:
        return 'The infant showed some responses but the pattern requires monitoring. '
            'A repeat screening is recommended within 4 weeks.';
      case BoaOutcome.suspectedHearingLoss:
        return "The infant did not respond clearly even to the app's loudest test sound (90 dB). "
            'This may indicate a hearing impairment. '
            'Immediate formal diagnostic evaluation is strongly recommended.';
    }
  }

  String get recommendation {
    switch (this) {
      case BoaOutcome.favorableHearingResponse:
        return 'Continue routine developmental monitoring. Schedule next screening at 3 months.';
      case BoaOutcome.monitor:
        return 'Repeat the BOA screening in 4 weeks. If concerns persist, refer for OAE testing.';
      case BoaOutcome.suspectedHearingLoss:
        return 'Refer immediately for formal diagnostic audiological evaluation including '
            'OAE, ABR, and/or ASSR testing at JNMC Audiology Department.';
    }
  }
}

// ── Single trial record ───────────────────────────────────────────────────────
class BoaTrial {
  final BoaDbLevel dbLevel;
  final BoaFrequency frequency;
  final BoaResponse response;
  final DateTime timestamp;
  final bool isCatchTrial;
  final double aiConfidence;
  final AiDetectionType aiDetection;
  final double noiseDb;        // Env noise during trial
  final double reliability;    // SNR of the response vs baseline
  final String? cvExplanation; // Human-readable AI reasoning

  /// Objective motion analysis of this trial (null if AI was unavailable).
  final BoaTrialAnalysis? analysis;

  /// Stimulus onset position inside the session video (ms), for review.
  final int? videoOffsetMs;

  /// Whether the answer was recorded automatically or by the person watching.
  final BoaDecider decidedBy;

  const BoaTrial({
    required this.dbLevel,
    required this.frequency,
    required this.response,
    required this.timestamp,
    this.isCatchTrial = false,
    this.aiConfidence = 0.0,
    this.aiDetection = AiDetectionType.none,
    this.noiseDb = 0.0,
    this.reliability = 0.0,
    this.cvExplanation,
    this.analysis,
    this.videoOffsetMs,
    this.decidedBy = BoaDecider.observer,
  });

  /// Copy with a corrected answer (the person changed the camera's answer).
  BoaTrial copyWith({BoaResponse? response, BoaDecider? decidedBy, double? reliability}) => BoaTrial(
        dbLevel: dbLevel,
        frequency: frequency,
        response: response ?? this.response,
        timestamp: timestamp,
        isCatchTrial: isCatchTrial,
        aiConfidence: aiConfidence,
        aiDetection: aiDetection,
        noiseDb: noiseDb,
        reliability: reliability ?? this.reliability,
        cvExplanation: cvExplanation,
        analysis: analysis,
        videoOffsetMs: videoOffsetMs,
        decidedBy: decidedBy ?? this.decidedBy,
      );

  /// Copy with a (late-arriving) AI analysis attached.
  BoaTrial copyWithAnalysis({
    required BoaTrialAnalysis? analysis,
    required AiDetectionType aiDetection,
    required double reliability,
  }) =>
      BoaTrial(
        dbLevel: dbLevel,
        frequency: frequency,
        response: response,
        timestamp: timestamp,
        isCatchTrial: isCatchTrial,
        aiConfidence: analysis?.confidence ?? 0,
        aiDetection: aiDetection,
        noiseDb: noiseDb,
        reliability: reliability,
        cvExplanation: analysis?.reason,
        analysis: analysis,
        videoOffsetMs: videoOffsetMs,
        decidedBy: decidedBy,
      );

  /// True when the observer's judgement and the AI verdict agree.
  /// Null when the AI was inconclusive/unavailable, the observer was
  /// uncertain, or the answer WAS the AI's (nothing independent to compare).
  bool? get aiAgrees {
    final a = analysis;
    if (decidedBy == BoaDecider.app) return null;
    if (a == null || a.verdict == BoaAiVerdict.inconclusive) return null;
    if (response == BoaResponse.uncertain) return null;
    return (a.verdict == BoaAiVerdict.response) ==
        (response == BoaResponse.responseDetected);
  }
}

// ── Objective (AI) motion analysis ────────────────────────────────────────────

/// Verdict of the on-device motion analysis for one trial. ADVISORY ONLY —
/// the trained observer's judgement is what drives the protocol.
enum BoaAiVerdict {
  response,
  noResponse,
  inconclusive;

  String get label {
    switch (this) {
      case BoaAiVerdict.response:     return 'Response detected';
      case BoaAiVerdict.noResponse:   return 'No response detected';
      case BoaAiVerdict.inconclusive: return 'Inconclusive';
    }
  }

  /// Compact code persisted in Firestore.
  String get code {
    switch (this) {
      case BoaAiVerdict.response:     return 'y';
      case BoaAiVerdict.noResponse:   return 'n';
      case BoaAiVerdict.inconclusive: return 'u';
    }
  }

  /// The observer button this verdict suggests.
  BoaResponse get suggestedResponse {
    switch (this) {
      case BoaAiVerdict.response:     return BoaResponse.responseDetected;
      case BoaAiVerdict.noResponse:   return BoaResponse.noResponse;
      case BoaAiVerdict.inconclusive: return BoaResponse.uncertain;
    }
  }
}

/// Behavioural response categories recognised by the motion engine.
enum BoaResponseType {
  none,
  startle,       // Whole-body startle / Moro-like burst
  bodyMovement,  // Localised limb / head / trunk movement
  stilling,      // Cessation of ongoing activity (quieting response)
  eyeOpening;    // Arousal: eyes open / widen (face visible only)

  String get label {
    switch (this) {
      case BoaResponseType.none:         return 'None';
      case BoaResponseType.startle:      return 'Startle (whole-body)';
      case BoaResponseType.bodyMovement: return 'Body / limb movement';
      case BoaResponseType.stilling:     return 'Stilling (activity stopped)';
      case BoaResponseType.eyeOpening:   return 'Eye opening (arousal)';
    }
  }
}

class BoaTrialAnalysis {
  final BoaAiVerdict verdict;
  final BoaResponseType responseType;

  /// Confidence in [verdict], 0–1.
  final double confidence;

  /// Time from stimulus onset to the first sustained movement (ms).
  final int? latencyMs;

  /// Peak motion, in robust standard deviations above the pre-stimulus baseline.
  final double peakZ;

  /// Fraction of the framed region that moved at the peak (0–1).
  final double peakActiveFraction;

  /// Fraction of response-window frames rejected (camera shake, lighting jump).
  final double artifactFraction;

  /// How active the infant was before the stimulus (0 = still, 1 = very active).
  final double baselineActivity;

  /// Plain-language explanation for the observer and the report.
  final String reason;

  /// Motion z-scores in [traceBinMs] bins from [traceStartMs] (before onset)
  /// to the end of the detection window.
  final List<double> trace;

  static const int traceStartMs = -3000;
  static const int traceBinMs = 200;

  const BoaTrialAnalysis({
    required this.verdict,
    required this.responseType,
    required this.confidence,
    required this.peakZ,
    required this.peakActiveFraction,
    required this.artifactFraction,
    required this.baselineActivity,
    required this.reason,
    this.latencyMs,
    this.trace = const [],
  });

  String get summary {
    switch (verdict) {
      case BoaAiVerdict.response:
        final lat = latencyMs != null ? ' at $latencyMs ms' : '';
        return '${responseType.label}$lat · ${(confidence * 100).round()}% confidence';
      case BoaAiVerdict.noResponse:
        return 'No movement above baseline · ${(confidence * 100).round()}% confidence';
      case BoaAiVerdict.inconclusive:
        return 'Inconclusive — $reason';
    }
  }
}

// ── Pre-test checklist item ───────────────────────────────────────────────────
class BoaChecklistItem {
  final String id;
  final String title;
  final String description;
  final IconData? icon;
  bool isChecked;

  BoaChecklistItem({
    required this.id,
    required this.title,
    required this.description,
    this.icon,
    this.isChecked = false,
  });
}

// ── CV Signal Scores (per-signal breakdown) ─────────────────────────────────────
class CvSignalScores {
  final double headTurn;
  final double eyeChange;
  final double bodyMovement;
  final double moroReflex;
  final double freezing;
  final double timing;
  final double pixelDiff;

  const CvSignalScores({
    this.headTurn = 0.0,
    this.eyeChange = 0.0,
    this.bodyMovement = 0.0,
    this.moroReflex = 0.0,
    this.freezing = 0.0,
    this.timing = 0.0,
    this.pixelDiff = 0.0,
  });

  Map<String, double> toMap() => {
    'headTurn': headTurn,
    'eyeChange': eyeChange,
    'bodyMovement': bodyMovement,
    'moroReflex': moroReflex,
    'freezing': freezing,
    'timing': timing,
    'pixelDiff': pixelDiff,
  };
}

// ── CV Explanation (human-readable per-trial output) ──────────────────────────
class CvExplanation {
  final String primaryBehavior;
  final int latencyMs;
  final double confidence;
  final String qualityNote;
  final List<AiDetectionType> detectedBehaviors;
  final List<String> warnings;
  final CvSignalScores signalScores;

  const CvExplanation({
    required this.primaryBehavior,
    required this.latencyMs,
    required this.confidence,
    this.qualityNote = '',
    this.detectedBehaviors = const [],
    this.warnings = const [],
    this.signalScores = const CvSignalScores(),
  });

  String toDisplayString() {
    if (confidence < 0.1) return 'No behavioral change detected within response window.';
    return '$primaryBehavior detected ${latencyMs}ms after stimulus. '
        'Confidence: ${(confidence * 100).toInt()}%. '
        '$qualityNote';
  }

  static CvExplanation empty() => const CvExplanation(
    primaryBehavior: 'None',
    latencyMs: 0,
    confidence: 0.0,
  );
}
