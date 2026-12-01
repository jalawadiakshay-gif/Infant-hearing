import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/clinical/ehdi_timeline.dart';
import 'package:infant_hearing_app/core/clinical/monthly_report.dart';
import 'package:infant_hearing_app/core/clinical/work_alerts.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/data/models/v2/referral.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/shared/utils/contact_actions.dart';

Child kid(
  String id, {
  required DateTime dob,
  DateTime? created,
  DateTime? lastDate,
  String? lastType,
  String? lastResult,
  String? village,
}) =>
    Child(
      childId: id,
      name: 'Baby $id',
      dob: dob,
      gender: 'F',
      parentName: 'P',
      parentPhone: '9876543210',
      createdBy: 'asha1',
      village: village,
      lastScreeningDate: lastDate,
      lastScreeningType: lastType,
      lastScreeningResult: lastResult,
      createdAt: created,
    );

Followup visit(String id, String childId, DateTime date, {bool done = false, DateTime? completedAt, String? outcome}) =>
    Followup(
      followupId: id,
      childId: childId,
      ashaId: 'asha1',
      visitDate: date,
      completed: done,
      completedAt: completedAt,
      outcome: outcome,
    );

Referral ref(String id, String childId, DateTime date, String status, {String? outcome, DateTime? updatedAt}) => Referral(
      referralId: id,
      childId: childId,
      ashaId: 'asha1',
      screeningId: 's',
      reason: 'r',
      hospital: 'H',
      status: status,
      date: date,
      outcome: outcome,
      updatedAt: updatedAt,
    );

Screening scr(String id, String childId, DateTime date, String type, String result) => Screening(
      screeningId: id,
      childId: childId,
      conductedBy: 'asha1',
      type: type,
      result: result,
      date: date,
    );

void main() {
  final now = DateTime(2026, 6, 15, 10);

  group('Work alerts', () {
    test('overdue and today visits, stale referral, unscreened infant', () {
      final children = [
        kid('a', dob: DateTime(2026, 1, 1), lastDate: DateTime(2026, 2, 1), lastType: 'q', lastResult: 'monitor'),
        kid('b', dob: DateTime(2026, 4, 1)), // > 1 month, never screened
        kid('c', dob: DateTime(2026, 6, 10)), // newborn, not yet due
      ];
      final alerts = WorkAlerts.compute(
        children: children,
        openFollowups: [
          visit('f1', 'a', DateTime(2026, 6, 10)),
          visit('f2', 'a', DateTime(2026, 6, 15)),
          visit('f3', 'a', DateTime(2026, 6, 20)), // future: no alert
        ],
        referrals: [ref('r1', 'a', DateTime(2026, 5, 20), 'pending')],
        now: now,
      );
      final kinds = alerts.map((a) => a.kind).toList();
      expect(kinds, contains(AlertKind.visitOverdue));
      expect(kinds, contains(AlertKind.visitToday));
      expect(kinds, contains(AlertKind.referralStale));
      expect(kinds, contains(AlertKind.notScreened));
      expect(alerts.where((a) => a.childId == 'c'), isEmpty);
      // High severity first.
      expect(alerts.first.severity, AlertSeverity.high);
    });

    test('BOA-referred infant over 3 months without diagnosis is flagged', () {
      final alerts = WorkAlerts.compute(
        children: [kid('a', dob: DateTime(2026, 1, 1), lastDate: DateTime(2026, 2, 1), lastType: 'boa', lastResult: 'refer')],
        openFollowups: const [],
        referrals: [ref('r1', 'a', DateTime(2026, 6, 10), 'scheduled')],
        now: now,
      );
      expect(alerts.map((a) => a.kind), [AlertKind.diagnosisOverdue]);
    });

    test('normal hearing result clears the diagnosis alert', () {
      final alerts = WorkAlerts.compute(
        children: [kid('a', dob: DateTime(2026, 1, 1), lastDate: DateTime(2026, 2, 1), lastType: 'boa', lastResult: 'refer')],
        openFollowups: const [],
        referrals: [ref('r1', 'a', DateTime(2026, 3, 1), 'tested', outcome: ReferralOutcome.normal)],
        now: now,
      );
      expect(alerts, isEmpty);
    });

    test('confirmed hearing loss without care plan after 6 months is flagged', () {
      final alerts = WorkAlerts.compute(
        children: [kid('a', dob: DateTime(2025, 11, 1), lastDate: DateTime(2025, 12, 1), lastType: 'boa', lastResult: 'refer')],
        openFollowups: const [],
        referrals: [ref('r1', 'a', DateTime(2026, 1, 5), 'tested', outcome: ReferralOutcome.hearingLoss)],
        now: now,
      );
      expect(alerts.map((a) => a.kind), [AlertKind.interventionOverdue]);
    });

    test('visits for children not in the list are ignored', () {
      final alerts = WorkAlerts.compute(
        children: const [],
        openFollowups: [visit('f1', 'ghost', DateTime(2026, 6, 1))],
        referrals: const [],
        now: now,
      );
      expect(alerts, isEmpty);
    });
  });

  group('EHDI with diagnostic results', () {
    final referred = kid('a', dob: DateTime(2026, 1, 1), lastDate: DateTime(2026, 2, 1), lastType: 'boa', lastResult: 'refer');

    test('normal hearing: diagnosis done, intervention not needed', () {
      final s = EhdiTimeline.forChild(referred,
          referrals: [ref('r', 'a', DateTime(2026, 2, 5), 'resolved', outcome: ReferralOutcome.normal)], now: now);
      expect(s[1].state, EhdiState.done);
      expect(s[2].state, EhdiState.notNeeded);
    });

    test('hearing loss, no care plan, past 6 months: intervention overdue', () {
      final s = EhdiTimeline.forChild(referred,
          referrals: [ref('r', 'a', DateTime(2026, 2, 5), 'tested', outcome: ReferralOutcome.hearingLoss)],
          now: DateTime(2026, 7, 15));
      expect(s[1].state, EhdiState.done);
      expect(s[2].state, EhdiState.overdue);
    });

    test('hearing loss with care plan (closed): intervention done', () {
      final s = EhdiTimeline.forChild(referred,
          referrals: [ref('r', 'a', DateTime(2026, 2, 5), 'resolved', outcome: ReferralOutcome.hearingLoss)], now: now);
      expect(s[2].state, EhdiState.done);
    });

    test('repeat test requested: diagnosis still open', () {
      final s = EhdiTimeline.forChild(referred,
          referrals: [ref('r', 'a', DateTime(2026, 2, 5), 'tested', outcome: ReferralOutcome.repeat)], now: now);
      expect(s[1].state, EhdiState.overdue); // baby is past 3 months
    });
  });

  group('Monthly report', () {
    test('counts registrations, screenings, results, referrals and visits for the month only', () {
      final children = [
        kid('a', dob: DateTime(2026, 5, 20), created: DateTime(2026, 6, 2), village: 'Rampur'),
        kid('b', dob: DateTime(2026, 3, 1), created: DateTime(2026, 6, 3), village: 'Rampur'),
        kid('c', dob: DateTime(2026, 1, 1), created: DateTime(2026, 5, 3), village: 'Sonpur'),
      ];
      final screenings = [
        scr('1', 'a', DateTime(2026, 6, 5), 'q', 'pass'), // first, at 16 days old
        scr('2', 'b', DateTime(2026, 6, 6), 'q', 'refer'), // first, at 3 months
        scr('3', 'b', DateTime(2026, 6, 10), 'boa', 'refer'),
        scr('4', 'c', DateTime(2026, 5, 10), 'q', 'monitor'), // previous month
        scr('5', 'c', DateTime(2026, 6, 12), 'q', 'monitor'), // not a first screening
      ];
      final report = MonthlyReport.compute(
        month: DateTime(2026, 6),
        children: children,
        screenings: screenings,
        referrals: [
          ref('r1', 'b', DateTime(2026, 6, 10), 'pending'),
          ref('r0', 'c', DateTime(2026, 5, 1), 'tested', outcome: ReferralOutcome.hearingLoss, updatedAt: DateTime(2026, 6, 4)),
        ],
        followups: [
          visit('f1', 'c', DateTime(2026, 6, 1), done: true, completedAt: DateTime(2026, 6, 1)),
          visit('f2', 'c', DateTime(2026, 6, 2), done: true, completedAt: DateTime(2026, 6, 2), outcome: VisitOutcome.moved),
          visit('f3', 'a', DateTime(2026, 6, 5)), // open and overdue
          visit('f4', 'a', DateTime(2026, 7, 5)), // open, future
        ],
        now: now,
      );
      expect(report.registered, 2);
      expect(report.villages, {'Rampur': 2});
      expect(report.screeningsTotal, 4);
      expect(report.questionnaires, 3);
      expect(report.boaTests, 1);
      expect(report.childrenScreened, 3);
      expect([report.pass, report.monitor, report.refer], [1, 1, 2]);
      expect(report.firstScreenings, 2);
      expect(report.firstScreenedBy1Month, 1);
      expect(report.referralsMade, 1);
      expect(report.referredChildIds, ['b']);
      expect(report.diagnosesRecorded, 1);
      expect(report.hearingLossConfirmed, 1);
      expect(report.visitsCompleted, 1);
      expect(report.visitsNotPossible, 1);
      expect(report.visitsOverdue, 1);
    });
  });

  group('Contact numbers', () {
    test('Indian mobile numbers are normalised', () {
      expect(ContactActions.normalise('9876543210'), '+919876543210');
      expect(ContactActions.normalise('+91 98765 43210'), '+919876543210');
      expect(ContactActions.normalise('09876543210'), '+919876543210');
      expect(ContactActions.normalise('Unknown'), isNull);
      expect(ContactActions.normalise('12345'), isNull);
    });
  });
}
