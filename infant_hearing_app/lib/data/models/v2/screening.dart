import 'package:cloud_firestore/cloud_firestore.dart';

/// Embedded trial data within a BOA screening.
class BoaTrialData {
  final int dbLevel; // 45, 70, 90
  final int freqHz;
  final String response; // 'y', 'n', 'u'
  final bool isCatch;
  final double aiConf;
  final String aiType; // BoaResponseType name: startle, bodyMovement, stilling, eyeOpening, none
  final int latencyMs;

  // ── Motion-engine fields (motion-v1). All optional for older records. ────
  final String? aiVerdict;        // 'y' response, 'n' no response, 'u' inconclusive
  final double? peakZ;            // peak motion in robust SDs above baseline
  final double? artifactFraction; // share of window frames rejected
  final int? videoOffsetMs;       // stimulus onset inside the session video
  final double? noiseDb;          // estimated ambient dB SPL at onset
  final List<double>? trace;      // z-scores, 200 ms bins from -3 s (to the end of the window)

  /// Sound played: 't' warble tone, 'v' voice "ba ba ba". Older records: 't'.
  final String stimulus;

  /// Who decided [response]: 'o' the person watching, 'a' automatically from
  /// the camera (nobody changed it). Older records: 'o'.
  final String decidedBy;

  const BoaTrialData({
    required this.dbLevel,
    required this.freqHz,
    required this.response,
    required this.isCatch,
    required this.aiConf,
    required this.aiType,
    required this.latencyMs,
    this.aiVerdict,
    this.peakZ,
    this.artifactFraction,
    this.videoOffsetMs,
    this.noiseDb,
    this.trace,
    this.stimulus = 't',
    this.decidedBy = 'o',
  });

  bool get isVoice => stimulus == 'v';
  bool get isAutomatic => decidedBy == 'a';

  factory BoaTrialData.fromMap(Map<String, dynamic> data) {
    return BoaTrialData(
      dbLevel: data['db'] ?? 0,
      freqHz: data['hz'] ?? 0,
      response: data['r'] ?? 'u',
      isCatch: data['c'] ?? false,
      aiConf: (data['ai'] as num?)?.toDouble() ?? 0.0,
      aiType: data['det'] ?? 'none',
      latencyMs: (data['ms'] as num?)?.toInt() ?? 0,
      aiVerdict: data['aiv'] as String?,
      peakZ: (data['z'] as num?)?.toDouble(),
      artifactFraction: (data['af'] as num?)?.toDouble(),
      videoOffsetMs: (data['vt'] as num?)?.toInt(),
      noiseDb: (data['nz'] as num?)?.toDouble(),
      trace: (data['tr'] as List<dynamic>?)?.map((e) => (e as num).toDouble()).toList(),
      stimulus: data['st'] as String? ?? 't',
      decidedBy: data['by'] as String? ?? 'o',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'db': dbLevel,
      'hz': freqHz,
      'r': response,
      'c': isCatch,
      'ai': aiConf,
      'det': aiType,
      'ms': latencyMs,
      if (aiVerdict != null) 'aiv': aiVerdict,
      if (peakZ != null) 'z': peakZ,
      if (artifactFraction != null) 'af': artifactFraction,
      if (videoOffsetMs != null) 'vt': videoOffsetMs,
      if (noiseDb != null) 'nz': noiseDb,
      if (trace != null && trace!.isNotEmpty) 'tr': trace,
      'st': stimulus,
      'by': decidedBy,
    };
  }
}

/// Unified model for a screening session (Questionnaire or BOA).
class Screening {
  final String screeningId;
  final String childId;
  final String conductedBy;
  final String type; // 'q', 'boa'
  final String result; // 'pass', 'refer', 'monitor', 'incomplete'
  final DateTime date;
  final bool isOffline;
  final String? clipPath; // Local or Firebase Storage path for review clip
  final String? videoUrl; // Firebase Storage URL for the recorded screening video
  final String? pdfUrl;   // Firebase Storage URL for the generated PDF report
  final DateTime? createdAt;

  // Questionnaire specific
  final Map<String, String>? qAnswers;
  final int? qScore;
  final double? qRiskPct;
  final int? qAgeMonths;

  // BOA specific
  final String? boaOutcome;
  final double? boaNoiseDb;
  final List<BoaTrialData>? boaTrials;
  final int? boaVideoDurationMs;
  final double? boaAiAgreement; // observer–AI agreement (0–1)
  final String? boaAiModel;     // e.g. 'motion-v1'
  final double? boaReliability; // session reliability index (0–1)
  final bool? boaVideoConsent;  // guardian consented to the session video

  const Screening({
    required this.screeningId,
    required this.childId,
    required this.conductedBy,
    required this.type,
    required this.result,
    required this.date,
    this.isOffline = false,
    this.clipPath,
    this.videoUrl,
    this.pdfUrl,
    this.createdAt,
    this.qAnswers,
    this.qScore,
    this.qRiskPct,
    this.qAgeMonths,
    this.boaOutcome,
    this.boaNoiseDb,
    this.boaTrials,
    this.boaVideoDurationMs,
    this.boaAiAgreement,
    this.boaAiModel,
    this.boaReliability,
    this.boaVideoConsent,
  });

  factory Screening.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Parse questionnaire map
    final qMap = data['q'] as Map<String, dynamic>?;

    // Parse BOA map
    final bMap = data['b'] as Map<String, dynamic>?;
    final trialsData = bMap?['trials'] as List<dynamic>?;
    final List<BoaTrialData>? parsedTrials = trialsData
        ?.map((t) => BoaTrialData.fromMap(t as Map<String, dynamic>))
        .toList();

    return Screening(
      screeningId: doc.id,
      childId: data['childId'] ?? '',
      conductedBy: data['conductedBy'] ?? '',
      type: data['type'] ?? '',
      result: data['result'] ?? '',
      date: (data['date'] as Timestamp).toDate(),
      isOffline: data['offline'] ?? false,
      clipPath: data['clipPath'],
      videoUrl: data['videoUrl'],
      pdfUrl: data['pdfUrl'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),

      qAnswers: qMap != null
          ? Map<String, String>.from(qMap['answers'] as Map)
          : null,
      qScore: qMap?['score'],
      qRiskPct: (qMap?['pct'] as num?)?.toDouble(),
      qAgeMonths: qMap?['age'],

      boaOutcome: bMap?['outcome'],
      boaNoiseDb: (bMap?['noise'] as num?)?.toDouble(),
      boaTrials: parsedTrials,
      boaVideoDurationMs: (bMap?['videoMs'] as num?)?.toInt(),
      boaAiAgreement: (bMap?['aiAgree'] as num?)?.toDouble(),
      boaAiModel: bMap?['aiModel'] as String?,
      boaReliability: (bMap?['rel'] as num?)?.toDouble(),
      boaVideoConsent: bMap?['consent'] as bool?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'childId': childId,
      'conductedBy': conductedBy,
      'type': type,
      'result': result,
      'date': Timestamp.fromDate(date),
      'offline': isOffline,
      if (clipPath != null) 'clipPath': clipPath,
      if (videoUrl != null) 'videoUrl': videoUrl,
      if (pdfUrl != null) 'pdfUrl': pdfUrl,
      if (type == 'q') 'q': {
        if (qAnswers != null) 'answers': qAnswers,
        if (qScore != null) 'score': qScore,
        if (qRiskPct != null) 'pct': qRiskPct,
        if (qAgeMonths != null) 'age': qAgeMonths,
      },
      if (type == 'boa') 'b': {
        if (boaOutcome != null) 'outcome': boaOutcome,
        if (boaNoiseDb != null) 'noise': boaNoiseDb,
        if (boaTrials != null) 'trials': boaTrials!.map((t) => t.toMap()).toList(),
        if (boaVideoDurationMs != null) 'videoMs': boaVideoDurationMs,
        if (boaAiAgreement != null) 'aiAgree': boaAiAgreement,
        if (boaAiModel != null) 'aiModel': boaAiModel,
        if (boaReliability != null) 'rel': boaReliability,
        if (boaVideoConsent != null) 'consent': boaVideoConsent,
      },
      // Device time, so a record made offline has its date at once.
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
    };
  }

  bool get isBoa => type == 'boa';
  bool get isQuestionnaire => type == 'q';

  @override
  String toString() => 'Screening(id: $screeningId, type: $type, result: $result)';
}
