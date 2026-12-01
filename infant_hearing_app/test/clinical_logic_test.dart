import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/clinical/ehdi_timeline.dart';
import 'package:infant_hearing_app/core/clinical/hearing_milestones.dart';
import 'package:infant_hearing_app/core/clinical/next_step.dart';
import 'package:infant_hearing_app/core/clinical/risk_flags.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/referral.dart';

Child child({
  required DateTime dob,
  DateTime? lastDate,
  String? lastType,
  String? lastResult,
  bool nicu = false,
  int? nicuDays,
  double? weight,
  int? gestation,
}) =>
    Child(
      childId: 'c1',
      name: 'Test',
      dob: dob,
      gender: 'F',
      parentName: 'P',
      parentPhone: '9876543210',
      createdBy: 'u1',
      riskNicu: nicu,
      nicuDuration: nicuDays,
      birthWeight: weight,
      gestationalAge: gestation,
      lastScreeningDate: lastDate,
      lastScreeningType: lastType,
      lastScreeningResult: lastResult,
    );

Referral referral(String status) => Referral(
      referralId: 'r1',
      childId: 'c1',
      ashaId: 'u1',
      screeningId: 's1',
      reason: 'x',
      hospital: 'H',
      status: status,
      date: DateTime(2026, 1, 1),
    );

void main() {
  final now = DateTime(2026, 6, 1);

  group('EHDI 1-3-6 timeline', () {
    test('unscreened newborn: screening due, later steps waiting', () {
      final s = EhdiTimeline.forChild(child(dob: DateTime(2026, 5, 20)), now: now);
      expect(s.map((e) => e.state), [EhdiState.due, EhdiState.waiting, EhdiState.waiting]);
    });

    test('unscreened 2-month-old: screening overdue', () {
      final s = EhdiTimeline.forChild(child(dob: DateTime(2026, 4, 1)), now: now);
      expect(s.first.state, EhdiState.overdue);
    });

    test('passed screening: diagnosis and intervention not needed', () {
      final s = EhdiTimeline.forChild(
        child(dob: DateTime(2026, 4, 1), lastDate: DateTime(2026, 4, 20), lastType: 'q', lastResult: 'pass'),
        now: now,
      );
      expect(s.map((e) => e.state), [EhdiState.done, EhdiState.notNeeded, EhdiState.notNeeded]);
    });

    test('referred at 2 months: diagnosis due before 3 months', () {
      final s = EhdiTimeline.forChild(
        child(dob: DateTime(2026, 4, 1), lastDate: DateTime(2026, 5, 25), lastType: 'boa', lastResult: 'refer'),
        now: now,
      );
      expect(s[1].state, EhdiState.due);
      expect(s[1].deadline, DateTime(2026, 7, 1));
    });

    test('referred and past 3 months without diagnosis: overdue', () {
      final s = EhdiTimeline.forChild(
        child(dob: DateTime(2026, 1, 1), lastDate: DateTime(2026, 2, 1), lastType: 'boa', lastResult: 'refer'),
        now: now,
      );
      expect(s[1].state, EhdiState.overdue);
    });

    test('diagnostic test recorded on the referral: step 2 done', () {
      final s = EhdiTimeline.forChild(
        child(dob: DateTime(2026, 1, 1), lastDate: DateTime(2026, 2, 1), lastType: 'boa', lastResult: 'refer'),
        referrals: [referral('tested')],
        now: now,
      );
      expect(s[1].state, EhdiState.done);
    });
  });

  group('Next step', () {
    test('never screened → start questionnaire', () {
      expect(NextStep.forChild(child(dob: DateTime(2026, 5, 1))).kind, NextStepKind.startQuestionnaire);
    });

    test('questionnaire refer → BOA test', () {
      final c = child(dob: DateTime(2026, 3, 1), lastDate: DateTime(2026, 5, 1), lastType: 'q', lastResult: 'refer');
      expect(NextStep.forChild(c).kind, NextStepKind.doBoa);
    });

    test('BOA refer → audiologist', () {
      final c = child(dob: DateTime(2026, 3, 1), lastDate: DateTime(2026, 5, 1), lastType: 'boa', lastResult: 'refer');
      expect(NextStep.forChild(c).kind, NextStepKind.seeAudiologist);
    });

    test('monitor → repeat the same screening', () {
      final q = child(dob: DateTime(2026, 3, 1), lastDate: DateTime(2026, 5, 1), lastType: 'q', lastResult: 'monitor');
      final b = child(dob: DateTime(2026, 3, 1), lastDate: DateTime(2026, 5, 1), lastType: 'boa', lastResult: 'monitor');
      expect(NextStep.forChild(q).kind, NextStepKind.repeatQuestionnaire);
      expect(NextStep.forChild(b).kind, NextStepKind.repeatBoa);
    });

    test('legacy BOA outcome names are understood', () {
      final c = child(
          dob: DateTime(2026, 3, 1), lastDate: DateTime(2026, 5, 1), lastType: 'boa', lastResult: 'suspectedHearingLoss');
      expect(NextStep.forChild(c).kind, NextStepKind.seeAudiologist);
    });
  });

  group('Risk flags', () {
    test('NICU > 5 days, preterm and very low birth weight are flagged', () {
      final c = child(dob: DateTime(2026, 1, 1), nicu: true, nicuDays: 9, weight: 1.2, gestation: 31);
      expect(riskFlagKeys(c), ['riskNicu5', 'riskPreterm', 'riskVlbw']);
    });

    test('term, normal weight, no NICU: no flags', () {
      final c = child(dob: DateTime(2026, 1, 1), weight: 3.1, gestation: 39);
      expect(riskFlagKeys(c), isEmpty);
    });
  });

  group('Milestone bands', () {
    test('age maps to the right band', () {
      expect(HearingMilestones.bandFor(0).titleKey, 'msBand0to3');
      expect(HearingMilestones.bandFor(5).titleKey, 'msBand4to6');
      expect(HearingMilestones.bandFor(9).titleKey, 'msBand7to12');
      expect(HearingMilestones.bandFor(18).titleKey, 'msBand13to24');
      expect(HearingMilestones.bandFor(40).titleKey, 'msBand13to24');
    });
  });
}
