import '../../data/models/v2/child.dart';
import '../../data/models/v2/followup.dart';
import '../../data/models/v2/referral.dart';
import 'result_level.dart';

enum AlertKind {
  /// A follow-up visit date has passed.
  visitOverdue,

  /// A follow-up visit is due today.
  visitToday,

  /// A referral is still "pending" two weeks after it was made.
  referralStale,

  /// Infant is over one month old and has never been screened (EHDI 1).
  notScreened,

  /// Referred infant is over three months old without a diagnostic result
  /// (EHDI 3).
  diagnosisOverdue,

  /// Hearing loss confirmed, no care plan yet and the infant is over six
  /// months old (EHDI 6).
  interventionOverdue,
}

enum AlertSeverity { high, medium }

class WorkAlert {
  final AlertKind kind;
  final AlertSeverity severity;
  final String childId;

  /// The date the alert is about (visit date, referral date, birth date).
  final DateTime date;

  /// Days overdue / waiting, where meaningful.
  final int days;
  final String? followupId;
  final String? referralId;

  const WorkAlert({
    required this.kind,
    required this.severity,
    required this.childId,
    required this.date,
    this.days = 0,
    this.followupId,
    this.referralId,
  });
}

/// Builds the ASHA worker's alert list from the live data, most urgent first.
class WorkAlerts {
  static const int staleReferralDays = 14;

  static List<WorkAlert> compute({
    required List<Child> children,
    required List<Followup> openFollowups,
    required List<Referral> referrals,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final today = DateTime(t.year, t.month, t.day);
    final alerts = <WorkAlert>[];
    final known = {for (final c in children) c.childId};

    for (final f in openFollowups) {
      if (f.completed || !known.contains(f.childId)) continue;
      final day = DateTime(f.visitDate.year, f.visitDate.month, f.visitDate.day);
      if (day.isBefore(today)) {
        alerts.add(WorkAlert(
          kind: AlertKind.visitOverdue,
          severity: AlertSeverity.high,
          childId: f.childId,
          date: f.visitDate,
          days: today.difference(day).inDays,
          followupId: f.followupId,
        ));
      } else if (day == today) {
        alerts.add(WorkAlert(
          kind: AlertKind.visitToday,
          severity: AlertSeverity.medium,
          childId: f.childId,
          date: f.visitDate,
          followupId: f.followupId,
        ));
      }
    }

    for (final r in referrals) {
      if (r.status != 'pending' || !known.contains(r.childId)) continue;
      final waited = today.difference(DateTime(r.date.year, r.date.month, r.date.day)).inDays;
      if (waited >= staleReferralDays) {
        alerts.add(WorkAlert(
          kind: AlertKind.referralStale,
          severity: AlertSeverity.high,
          childId: r.childId,
          date: r.date,
          days: waited,
          referralId: r.referralId,
        ));
      }
    }

    final byChild = <String, List<Referral>>{};
    for (final r in referrals) {
      byChild.putIfAbsent(r.childId, () => []).add(r);
    }

    for (final c in children) {
      DateTime at(int months) => DateTime(c.dob.year, c.dob.month + months, c.dob.day);
      final refs = byChild[c.childId] ?? const <Referral>[];

      if (c.lastScreeningDate == null && today.isAfter(at(1))) {
        alerts.add(WorkAlert(
          kind: AlertKind.notScreened,
          severity: AlertSeverity.medium,
          childId: c.childId,
          date: c.dob,
          days: today.difference(at(1)).inDays,
        ));
        continue;
      }

      final hearingLoss = refs.any((r) => r.outcome == ReferralOutcome.hearingLoss);
      final diagnosed = hearingLoss ||
          refs.any((r) =>
              r.outcome == ReferralOutcome.normal ||
              (r.outcome == null && (r.status == 'tested' || r.status == 'resolved')));
      final referredByBoa =
          ResultLevel.of(c.lastScreeningResult ?? c.status) == ResultLevel.refer && c.lastScreeningType == 'boa';

      if (referredByBoa && !diagnosed && today.isAfter(at(3))) {
        alerts.add(WorkAlert(
          kind: AlertKind.diagnosisOverdue,
          severity: AlertSeverity.high,
          childId: c.childId,
          date: c.dob,
          days: today.difference(at(3)).inDays,
        ));
      }

      if (hearingLoss &&
          !refs.any((r) => r.outcome == ReferralOutcome.hearingLoss && r.status == 'resolved') &&
          today.isAfter(at(6))) {
        alerts.add(WorkAlert(
          kind: AlertKind.interventionOverdue,
          severity: AlertSeverity.high,
          childId: c.childId,
          date: c.dob,
          days: today.difference(at(6)).inDays,
        ));
      }
    }

    alerts.sort((a, b) {
      final s = a.severity.index.compareTo(b.severity.index);
      if (s != 0) return s;
      return b.days.compareTo(a.days);
    });
    return alerts;
  }
}
