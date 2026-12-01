import 'package:infant_hearing_app/core/localization/app_localizations.dart';

/// The questionnaire asks Yes / No only. [partial] is kept solely to read
/// records saved by older versions (it was the "partly / sometimes" answer).
enum AnswerValue { yes, partial, no, unanswered }

extension AnswerValueExtension on AnswerValue {
  double get score {
    switch (this) {
      case AnswerValue.yes:
        return 1.0;
      case AnswerValue.partial:
        return 0.5;
      case AnswerValue.no:
        return 0.0;
      case AnswerValue.unanswered:
        return 0.0;
    }
  }

  String get label {
    switch (this) {
      case AnswerValue.yes:
        return 'Yes';
      case AnswerValue.partial:
        return 'Partial';
      case AnswerValue.no:
        return 'No';
      case AnswerValue.unanswered:
        return '';
    }
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case AnswerValue.yes:
        return l10n.yes;
      case AnswerValue.partial:
        return l10n.pdfPartialLabel;
      case AnswerValue.no:
        return l10n.no;
      case AnswerValue.unanswered:
        return '';
    }
  }
}

enum RiskResult { pass, monitor, refer }

extension RiskResultExtension on RiskResult {
  String get label {
    switch (this) {
      case RiskResult.pass:
        return 'PASS';
      case RiskResult.monitor:
        return 'MONITOR';
      case RiskResult.refer:
        return 'REFER';
    }
  }

  String get explanation {
    switch (this) {
      case RiskResult.pass:
        return 'No significant risk factors were identified. Continue regular developmental monitoring and schedule the next screening in 3 months.';
      case RiskResult.monitor:
        return 'Some risk indicators were noted. Please repeat this questionnaire in 4 weeks and watch closely for any changes in your baby\'s hearing behaviour.';
      case RiskResult.refer:
        return 'Multiple risk factors identified. A formal hearing evaluation (OAE/ABR test) is strongly recommended. Please visit JNMC Audiology at the earliest.';
    }
  }
}

// ── Question model — multilingual ──────────────────────────────────────────────
class Question {
  final String id;

  /// Multilingual text map. Keys: 'en', 'hi', 'kn'
  final Map<String, String> text;

  final bool scored;

  /// True when "Yes" is the HEALTHY answer (e.g. "Does the baby turn toward
  /// sounds?"). For these questions "No" is the risk indicator, so scoring is
  /// inverted: No=1, Partial=0.5, Yes=0.
  final bool reverseScored;

  final int? minAgeMonths;
  final int? maxAgeMonths;

  const Question({
    required this.id,
    required this.text,
    this.scored = true,
    this.reverseScored = false,
    this.minAgeMonths,
    this.maxAgeMonths,
  });

  /// Risk points contributed by [answer] (0 = no concern, 1 = full concern).
  /// Unanswered always contributes 0.
  double riskScoreFor(AnswerValue answer) {
    if (answer == AnswerValue.unanswered) return 0.0;
    return reverseScored ? 1.0 - answer.score : answer.score;
  }

  /// Returns text for [languageCode], falls back to English.
  String localizedText(String languageCode) {
    return text[languageCode] ?? text['en'] ?? '';
  }
}

// ── Section model ──────────────────────────────────────────────────────────────
class QuestionnaireSection {
  final int index;
  final Map<String, String> title;
  final Map<String, String> subtitle;
  final List<Question> questions;

  const QuestionnaireSection({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.questions,
  });

  String localizedTitle(String langCode) => title[langCode] ?? title['en'] ?? '';
  String localizedSubtitle(String langCode) => subtitle[langCode] ?? subtitle['en'] ?? '';
}

// ── Answer model ───────────────────────────────────────────────────────────────
class QuestionAnswer {
  final String questionId;
  final AnswerValue value;

  const QuestionAnswer({
    required this.questionId,
    required this.value,
  });

  QuestionAnswer copyWith({AnswerValue? value}) => QuestionAnswer(
        questionId: questionId,
        value: value ?? this.value,
      );
}

// ── Scoring result ─────────────────────────────────────────────────────────────
class ScoringResult {
  final double totalScore;
  final double maxScore;
  final double riskPercentage;
  final RiskResult result;
  final Map<int, double> sectionScores;

  const ScoringResult({
    required this.totalScore,
    required this.maxScore,
    required this.riskPercentage,
    required this.result,
    required this.sectionScores,
  });
}

/// Reads an answer as stored in Firestore ("AnswerValue.yes" or "yes").
AnswerValue parseStoredAnswer(String raw) {
  final v = raw.split('.').last.trim();
  return AnswerValue.values.firstWhere((a) => a.name == v, orElse: () => AnswerValue.unanswered);
}

/// Scores a questionnaire. The single source of the scoring rules — used when
/// a questionnaire is completed and when its report is rebuilt from the
/// stored answers.
///
/// Every question has the same weight (as the WHO / JCIH-based checklist is
/// used by the programme doctors): an answer that shows a concern counts 1
/// point, and the risk is the share of points out of the questions asked: up
/// to 30% Pass, 31–60% Monitor, above 60% Refer. (Old records may contain the
/// former "partly" answer, which still counts ½.)
ScoringResult scoreAnswers(List<QuestionnaireSection> sections, Map<String, AnswerValue> answers) {
  double totalScore = 0;
  double maxScore = 0;
  final Map<int, double> sectionScores = {};

  for (final section in sections) {
    double sectionScore = 0;
    double sectionMax = 0;

    for (final question in section.questions) {
      if (!question.scored) continue;
      final answer = answers[question.id] ?? AnswerValue.unanswered;
      sectionScore += question.riskScoreFor(answer);
      sectionMax += 1.0;
    }

    sectionScores[section.index] = sectionMax > 0 ? (sectionScore / sectionMax) * 100 : 0;
    totalScore += sectionScore;
    maxScore += sectionMax;
  }

  final riskPct = maxScore > 0 ? (totalScore / maxScore) * 100 : 0.0;

  final RiskResult result;
  if (riskPct <= 30) {
    result = RiskResult.pass;
  } else if (riskPct <= 60) {
    result = RiskResult.monitor;
  } else {
    result = RiskResult.refer;
  }

  return ScoringResult(
    totalScore: totalScore,
    maxScore: maxScore,
    riskPercentage: riskPct,
    result: result,
    sectionScores: sectionScores,
  );
}
