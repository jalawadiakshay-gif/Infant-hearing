import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;

import '../../../core/localization/app_localizations.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/screening.dart';
import '../../../data/services/v2/media_upload_queue.dart';
import '../../boa/domain/boa_models.dart';
import '../../boa/services/boa_report_service.dart';
import '../../questionnaire/models/questionnaire_data.dart';
import '../../questionnaire/models/questionnaire_models.dart';
import '../../questionnaire/services/questionnaire_report_service.dart';

/// Short report number printed on the PDF and shown in the dashboard,
/// e.g. "Q-1A2B3C4D" or "BOA-1A2B3C4D" (first 8 characters of the screening ID).
/// The dashboard computes the same value (admin_dashboard/lib/report.ts).
String reportNumber(String type, String screeningId) {
  final prefix = type == 'boa' ? 'BOA' : 'Q';
  final id = screeningId.replaceAll('-', '');
  return '$prefix-${(id.length > 8 ? id.substring(0, 8) : id).toUpperCase()}';
}

/// Whole months between [dob] and [at] (never negative).
int monthsBetween(DateTime dob, DateTime at) {
  var months = (at.year - dob.year) * 12 + at.month - dob.month;
  if (at.day < dob.day) months--;
  return months < 0 ? 0 : months;
}

/// Stores the clinical PDF report of every screening in Firebase Storage
/// (`screenings/{id}/report.pdf`, linked as `pdfUrl` on the screening) so the
/// doctor can open the original report from the dashboard.
///
/// The PDF is always built from the SAVED screening record — right after a
/// screening and when an older screening is backfilled — so every stored
/// report has the same layout. The stored copy is the clinical report in
/// English, the language of the hospital record.
class ScreeningReportArchive {
  ScreeningReportArchive({
    required MediaUploadQueue queue,
    required Stream<List<Screening>> Function(String uid) screeningsByUser,
  })  : _queue = queue,
        _screeningsByUser = screeningsByUser;

  final MediaUploadQueue _queue;
  final Stream<List<Screening>> Function(String uid) _screeningsByUser;
  final Set<String> _backfilled = {};
  AppLocalizations? _english;

  Future<AppLocalizations> _l10n() async {
    final cached = _english;
    if (cached != null) return cached;
    final l = AppLocalizations(const Locale('en'));
    await l.load();
    return _english = l;
  }

  /// Builds the clinical PDF of [s] from the stored record.
  Future<Uint8List> buildPdf(Screening s, {Child? child}) async {
    final l10n = await _l10n();
    final name = child != null && child.name.trim().isNotEmpty ? child.name.trim() : 'Baby';
    final number = reportNumber(s.type, s.screeningId);

    if (s.type == 'boa') {
      return BoaReportService().generateReportBytes(
        reportType: BoaReportType.clinical,
        babyName: name,
        age: child != null ? '${monthsBetween(child.dob, s.date)}' : 'N/A',
        screeningId: number,
        outcome: boaOutcomeOf(s),
        trials: trialsFromRecord(s),
        l10n: l10n,
        screeningDate: s.date,
        childCode: child?.childCode,
      );
    }

    final age = s.qAgeMonths ?? (child != null ? monthsBetween(child.dob, s.date) : 0);
    final answers = answersFromRecord(s);
    final sections = sectionsForRecord(age, answers);
    final scored = scoreAnswers(sections, answers);
    return QuestionnaireReportService().generateReportBytes(
      reportType: ReportType.clinical,
      babyName: name,
      age: '$age',
      screeningId: number,
      result: ScoringResult(
        totalScore: scored.totalScore,
        maxScore: scored.maxScore,
        // The result and risk score decided at screening time are what the
        // record says — a report never re-grades an old screening.
        riskPercentage: s.qRiskPct ?? scored.riskPercentage,
        result: RiskResult.values.firstWhere((r) => r.name == s.result, orElse: () => scored.result),
        sectionScores: scored.sectionScores,
      ),
      sections: sections,
      answers: answers,
      langCode: 'en',
      l10n: l10n,
      screeningDate: s.date,
      childCode: child?.childCode,
    );
  }

  /// Builds the report of a just-saved screening and queues it for upload: it
  /// goes up at once when online, otherwise as soon as the phone is back
  /// online. Never throws — a report problem must not affect the saved result.
  Future<void> archive(Screening s, {Child? child}) async {
    try {
      final bytes = await buildPdf(s, child: child);
      await _queue.enqueue(screeningId: s.screeningId, pdfBytes: bytes);
      unawaited(_queue.processPending());
    } catch (e, st) {
      debugPrint('[ReportArchive] report for ${s.screeningId} not stored: $e\n$st');
    }
  }

  /// Stores reports for this user's earlier screenings that have none yet
  /// (screenings from before reports were stored, or whose upload was lost).
  /// Runs once per user per app start, a little after start-up, at most
  /// [limit] screenings per run (newest first).
  Future<void> backfill({
    required String uid,
    required Child? Function(String childId) childById,
    int limit = 15,
    Duration startDelay = const Duration(seconds: 20),
  }) async {
    if (uid.isEmpty || !_backfilled.add(uid)) return;
    try {
      await Future<void>.delayed(startDelay);
      final all = await _screeningsByUser(uid).first.timeout(const Duration(seconds: 30));
      final queued = (await _queue.pending()).map((e) => e.screeningId).toSet();
      final missing = all
          .where((s) =>
              (s.pdfUrl ?? '').isEmpty &&
              s.screeningId.isNotEmpty &&
              !queued.contains(s.screeningId) &&
              (s.type == 'q' || s.type == 'boa') &&
              const {'pass', 'monitor', 'refer'}.contains(s.result))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      var stored = 0;
      for (final s in missing) {
        if (stored >= limit) break;
        final child = childById(s.childId);
        if (child == null) continue; // not on this phone
        try {
          final bytes = await buildPdf(s, child: child);
          await _queue.enqueue(screeningId: s.screeningId, pdfBytes: bytes);
          stored++;
        } catch (e) {
          debugPrint('[ReportArchive] backfill skipped ${s.screeningId}: $e');
        }
        // Keep the UI responsive between documents.
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (stored > 0) {
        debugPrint('[ReportArchive] backfilled $stored report(s)');
        unawaited(_queue.processPending());
      }
    } catch (e) {
      debugPrint('[ReportArchive] backfill not possible now: $e');
      _backfilled.remove(uid); // try again on the next start
    }
  }

  // ── Rebuilding report inputs from a stored record ──────────────────────────

  static Map<String, AnswerValue> answersFromRecord(Screening s) => {
        for (final e in (s.qAnswers ?? const <String, String>{}).entries) e.key: parseStoredAnswer(e.value),
      };

  /// The questionnaire sections as they were answered. Normally that is the
  /// age band for [ageMonths]; when a record was made with a different band
  /// (older app version), the questions that were actually answered are shown.
  static List<QuestionnaireSection> sectionsForRecord(int ageMonths, Map<String, AnswerValue> answers) {
    final byAge = QuestionnaireData.getSections(babyAgeMonths: ageMonths);
    if (answers.isEmpty) return byAge;

    // Every question that exists at any age, per section — retired questions
    // first (they were asked before their replacements, in older records).
    final every = <int, List<Question>>{
      for (final e in QuestionnaireData.retiredQuestions.entries) e.key: [...e.value],
    };
    for (var a = 0; a <= 12; a++) {
      for (final section in QuestionnaireData.getSections(babyAgeMonths: a)) {
        final list = every.putIfAbsent(section.index, () => <Question>[]);
        for (final q in section.questions) {
          if (!list.any((x) => x.id == q.id)) list.add(q);
        }
      }
    }

    return [
      for (final section in byAge) _answeredSection(section, every[section.index] ?? section.questions, answers),
    ];
  }

  static QuestionnaireSection _answeredSection(
    QuestionnaireSection section,
    List<Question> every,
    Map<String, AnswerValue> answers,
  ) {
    final answered = every.where((q) => answers.containsKey(q.id)).toList();
    final current = section.questions.map((q) => q.id).toSet();
    if (answered.isEmpty || answered.every((q) => current.contains(q.id))) return section;
    return QuestionnaireSection(
      index: section.index,
      title: section.title,
      subtitle: section.subtitle,
      questions: answered,
    );
  }

  static BoaOutcome boaOutcomeOf(Screening s) {
    for (final o in BoaOutcome.values) {
      if (o.name == s.boaOutcome) return o;
    }
    switch (s.result) {
      case 'pass':
        return BoaOutcome.favorableHearingResponse;
      case 'refer':
        return BoaOutcome.suspectedHearingLoss;
      default:
        return BoaOutcome.monitor;
    }
  }

  /// BOA trials as the report needs them. Exact for every field the report
  /// prints (stimulus level and sound, answer and who decided it, AI verdict /
  /// type / latency / confidence, video time).
  static List<BoaTrial> trialsFromRecord(Screening s) {
    return [
      for (final t in s.boaTrials ?? const <BoaTrialData>[])
        BoaTrial(
          dbLevel: BoaDbLevel.values.firstWhere((d) => d.value == t.dbLevel, orElse: () => BoaDbLevel.db70),
          frequency: t.isVoice
              ? BoaFrequency.voice
              : t.freqHz == 3000
                  ? BoaFrequency.freq3kHz
                  : t.freqHz == 0
                      ? BoaFrequency.broadbandNoise
                      : BoaFrequency.freq1kHz,
          decidedBy: BoaDecider.fromCode(t.decidedBy),
          response: t.response == 'y'
              ? BoaResponse.responseDetected
              : t.response == 'n'
                  ? BoaResponse.noResponse
                  : BoaResponse.uncertain,
          timestamp: s.date,
          isCatchTrial: t.isCatch,
          aiConfidence: t.aiConf,
          analysis: _analysisOf(t),
          videoOffsetMs: t.videoOffsetMs,
        ),
    ];
  }

  static BoaTrialAnalysis? _analysisOf(BoaTrialData t) {
    final BoaAiVerdict verdict;
    switch (t.aiVerdict) {
      case 'y':
        verdict = BoaAiVerdict.response;
      case 'n':
        verdict = BoaAiVerdict.noResponse;
      case 'u':
        verdict = BoaAiVerdict.inconclusive;
      default:
        return null; // recorded before the motion engine: no AI verdict stored
    }
    return BoaTrialAnalysis(
      verdict: verdict,
      responseType: BoaResponseType.values.firstWhere((v) => v.name == t.aiType, orElse: () => BoaResponseType.none),
      confidence: t.aiConf,
      latencyMs: t.latencyMs > 0 ? t.latencyMs : null,
      peakZ: t.peakZ ?? 0,
      peakActiveFraction: 0,
      artifactFraction: t.artifactFraction ?? 0,
      baselineActivity: 0,
      reason: '',
    );
  }
}
