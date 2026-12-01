import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/features/questionnaire/models/questionnaire_data.dart';
import 'package:infant_hearing_app/features/questionnaire/models/questionnaire_models.dart';

void main() {
  group('Question.riskScoreFor', () {
    const risk = Question(id: 'r', text: {'en': 'NICU > 5 days?'});
    const healthy = Question(
      id: 'h',
      text: {'en': 'Turns toward sound?'},
      reverseScored: true,
    );

    test('risk-factor question: Yes is the concern', () {
      expect(risk.riskScoreFor(AnswerValue.yes), 1.0);
      expect(risk.riskScoreFor(AnswerValue.partial), 0.5);
      expect(risk.riskScoreFor(AnswerValue.no), 0.0);
      expect(risk.riskScoreFor(AnswerValue.unanswered), 0.0);
    });

    test('hearing-behaviour question: No is the concern', () {
      expect(healthy.riskScoreFor(AnswerValue.yes), 0.0);
      expect(healthy.riskScoreFor(AnswerValue.partial), 0.5);
      expect(healthy.riskScoreFor(AnswerValue.no), 1.0);
      expect(healthy.riskScoreFor(AnswerValue.unanswered), 0.0);
    });
  });

  test('every Auditory Behaviour question is reverse-scored, at every age', () {
    for (var age = 0; age <= 12; age++) {
      final section = QuestionnaireData.getSections(babyAgeMonths: age)
          .firstWhere((s) => s.index == 2);
      expect(section.questions, isNotEmpty);
      for (final q in section.questions) {
        expect(q.reverseScored, isTrue, reason: '${q.id} at $age months');
      }
    }
  });

  List<String> auditoryIds(int age) => QuestionnaireData.getSections(babyAgeMonths: age)
      .firstWhere((s) => s.index == 2)
      .questions
      .map((q) => q.id)
      .toList();

  test('Auditory Behaviour questions follow the age band', () {
    expect(auditoryIds(0), ['s2_q1', 's2_q2']);
    expect(auditoryIds(10), ['s2_q9', 's2_q10']);
    expect(auditoryIds(12), ['s2_q9', 's2_q10']);
  });

  test('toddlers older than 12 months get the oldest band, not newborn questions', () {
    for (final age in [13, 18, 24, 36]) {
      expect(auditoryIds(age), ['s2_q9', 's2_q10'], reason: '$age months');
    }
  });

  group('every question has the same weight', () {
    test('at every age, every question is scored and a concern is worth exactly 1 point', () {
      for (var age = 0; age <= 24; age++) {
        for (final section in QuestionnaireData.getSections(babyAgeMonths: age)) {
          for (final q in section.questions) {
            expect(q.scored, isTrue, reason: '${q.id} at $age months');
            final concern = q.reverseScored ? AnswerValue.no : AnswerValue.yes;
            final healthy = q.reverseScored ? AnswerValue.yes : AnswerValue.no;
            expect(q.riskScoreFor(concern), 1.0, reason: q.id);
            expect(q.riskScoreFor(AnswerValue.partial), 0.5, reason: q.id);
            expect(q.riskScoreFor(healthy), 0.0, reason: q.id);
          }
        }
      }
    });

    test('basic information counts too: born before 37 weeks is a concern', () {
      final s0 = QuestionnaireData.getSections(babyAgeMonths: 2).firstWhere((s) => s.index == 0);
      final premature = s0.questions.firstWhere((q) => q.id == 's0_q4');
      expect(premature.riskScoreFor(AnswerValue.yes), 1.0);
      expect(premature.riskScoreFor(AnswerValue.no), 0.0);
      // Birth weight and delivery are still asked the healthy way round.
      expect(s0.questions.where((q) => q.id != 's0_q4').map((q) => q.reverseScored), everyElement(isTrue));
    });

    test('the risk is the share of concern points out of the questions asked', () {
      final sections = QuestionnaireData.getSections(babyAgeMonths: 3);
      final all = sections.expand((s) => s.questions).toList();
      // Answer everything healthily, then mark 5 questions from different sections as concerns.
      final answers = {for (final q in all) q.id: q.reverseScored ? AnswerValue.yes : AnswerValue.no};
      final picked = [all.first, all[5], all[12], all[20], all.last];
      for (final q in picked) {
        answers[q.id] = q.reverseScored ? AnswerValue.no : AnswerValue.yes;
      }
      final result = scoreAnswers(sections, answers);
      expect(result.maxScore, all.length.toDouble());
      expect(result.totalScore, 5);
      expect(result.riskPercentage, closeTo(500 / all.length, 1e-9));
      // Which questions they are does not matter — only how many.
      final other = {for (final q in all) q.id: q.reverseScored ? AnswerValue.yes : AnswerValue.no};
      for (final q in all.reversed.take(5)) {
        other[q.id] = q.reverseScored ? AnswerValue.no : AnswerValue.yes;
      }
      expect(scoreAnswers(sections, other).riskPercentage, result.riskPercentage);
    });
  });

  group('JCIH risk-indicator questions (Yes / No)', () {
    // The programme's 13 questions, in its order: id → (section, English text).
    const jcih = <String, (int, String)>{
      's1_q1': (1, 'Does anyone in your family have permanent hearing loss that started during childhood?'),
      's1_q4': (1, 'Did the mother have any serious infections during pregnancy, such as rubella or CMV?'),
      's0_q4': (0, 'Was your baby born prematurely (before 37 weeks of pregnancy)?'),
      's1_q2': (1, 'Was your baby admitted to a special newborn care unit (NICU) for more than 5 days?'),
      's1_q5': (1, 'Did your baby have severe jaundice (yellowing of the skin or eyes) that required a blood exchange procedure?'),
      's1_q6': (1, 'Does your baby have any birth defects affecting the ears, face, or head?'),
      's1_q9': (1, 'Has your baby been diagnosed with a genetic condition that may affect hearing?'),
      's1_q7': (1, 'Has your baby ever had meningitis, a serious infection around the brain?'),
      's1_q11': (1, 'Has your baby ever suffered a serious head injury or skull fracture?'),
      's1_q12': (1, 'Has your baby had repeated ear infections or fluid buildup in the ears?'),
      's3_q5': (3, 'Does your baby seem not to respond to loud sounds?'),
      's4_q1': (4, 'Does your baby seem not to respond to your voice or familiar sounds as expected for their age?'),
      's4_q5': (4, 'Have you noticed that your baby has stopped responding to sounds they previously reacted to?'),
    };

    test('all 13 are asked at every age, in their section, worded as given, Yes = concern', () {
      for (var age = 0; age <= 24; age++) {
        final sections = QuestionnaireData.getSections(babyAgeMonths: age);
        jcih.forEach((id, spec) {
          final section = sections.firstWhere((s) => s.index == spec.$1);
          final q = section.questions.where((q) => q.id == id).toList();
          expect(q, hasLength(1), reason: '$id at $age months');
          expect(q.single.text['en'], spec.$2);
          expect(q.single.reverseScored, isFalse, reason: id);
          expect(q.single.riskScoreFor(AnswerValue.yes), 1.0, reason: id);
          expect(q.single.riskScoreFor(AnswerValue.no), 0.0, reason: id);
        });
      }
    });

    test('the medical factors follow the programme order', () {
      final s1 = QuestionnaireData.getSections().firstWhere((s) => s.index == 1);
      final ids = s1.questions.map((q) => q.id).toList();
      expect(ids.take(9), ['s1_q1', 's1_q4', 's1_q2', 's1_q5', 's1_q6', 's1_q9', 's1_q7', 's1_q11', 's1_q12']);
    });

    test('every question, old or new, has text in all 4 languages and a unique id', () {
      final ids = <String>{};
      final all = [
        for (var age = 0; age <= 12; age++)
          for (final s in QuestionnaireData.getSections(babyAgeMonths: age)) ...s.questions,
      ];
      final retired = QuestionnaireData.retiredQuestions.values.expand((l) => l).toList();
      for (final q in [...all, ...retired]) {
        for (final lang in ['en', 'hi', 'kn', 'mr']) {
          expect(q.text[lang]?.trim(), isNotEmpty, reason: '${q.id} $lang');
        }
      }
      for (final q in all) {
        ids.add(q.id);
      }
      for (final q in retired) {
        expect(ids.contains(q.id), isFalse, reason: 'retired ${q.id} must not be asked again');
      }
    });

    test('the answer card offers Yes and No only (no "partial")', () {
      final src = File('lib/features/questionnaire/widgets/question_card.dart').readAsStringSync();
      expect(src.contains('AnswerValue.partial'), isFalse);
      expect(src.contains('AnswerValue.yes'), isTrue);
      expect(src.contains('AnswerValue.no'), isTrue);
    });
  });
}
