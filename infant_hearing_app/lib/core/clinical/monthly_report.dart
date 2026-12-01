import '../../data/models/v2/child.dart';
import '../../data/models/v2/followup.dart';
import '../../data/models/v2/referral.dart';
import '../../data/models/v2/screening.dart';
import 'result_level.dart';

/// Monthly activity figures for one ASHA worker — what a supervisor (ANM /
/// PHC medical officer) needs for programme reporting.
class MonthlyReport {
  /// First day of the reported month.
  final DateTime month;

  final int registered;
  final int screeningsTotal;
  final int questionnaires;
  final int boaTests;
  final int childrenScreened;
  final int pass;
  final int monitor;
  final int refer;

  /// Children whose FIRST screening ever happened in this month …
  final int firstScreenings;

  /// … and how many of those were screened by 1 month of age (EHDI goal).
  final int firstScreenedBy1Month;

  final int referralsMade;
  final int diagnosesRecorded;
  final int hearingLossConfirmed;
  final int visitsCompleted;
  final int visitsNotPossible;

  /// Open visits whose date had passed at the end of the month (or today).
  final int visitsOverdue;

  /// Registrations this month by village.
  final Map<String, int> villages;

  /// Children referred this month (for the referral register).
  final List<String> referredChildIds;

  const MonthlyReport({
    required this.month,
    required this.registered,
    required this.screeningsTotal,
    required this.questionnaires,
    required this.boaTests,
    required this.childrenScreened,
    required this.pass,
    required this.monitor,
    required this.refer,
    required this.firstScreenings,
    required this.firstScreenedBy1Month,
    required this.referralsMade,
    required this.diagnosesRecorded,
    required this.hearingLossConfirmed,
    required this.visitsCompleted,
    required this.visitsNotPossible,
    required this.visitsOverdue,
    required this.villages,
    required this.referredChildIds,
  });

  static MonthlyReport compute({
    required DateTime month,
    required List<Child> children,
    required List<Screening> screenings,
    required List<Referral> referrals,
    required List<Followup> followups,
    DateTime? now,
  }) {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1); // exclusive
    bool inMonth(DateTime? d) => d != null && !d.isBefore(start) && d.isBefore(end);

    final t = now ?? DateTime.now();
    final cutoff = t.isBefore(end) ? DateTime(t.year, t.month, t.day) : end;

    final registeredKids = children.where((c) => inMonth(c.createdAt)).toList();
    final villages = <String, int>{};
    for (final c in registeredKids) {
      final v = (c.village ?? '').trim();
      final key = v.isEmpty ? '—' : v;
      villages[key] = (villages[key] ?? 0) + 1;
    }

    final monthScreenings = screenings.where((s) => inMonth(s.date)).toList();
    var pass = 0, monitor = 0, refer = 0;
    for (final s in monthScreenings) {
      switch (ResultLevel.of(s.result)) {
        case ResultLevel.pass:
          pass++;
          break;
        case ResultLevel.monitor:
          monitor++;
          break;
        case ResultLevel.refer:
          refer++;
          break;
        case ResultLevel.pending:
          break;
      }
    }

    // First-ever screening per child.
    final firstDate = <String, DateTime>{};
    for (final s in screenings) {
      final d = firstDate[s.childId];
      if (d == null || s.date.isBefore(d)) firstDate[s.childId] = s.date;
    }
    final dobById = {for (final c in children) c.childId: c.dob};
    var firsts = 0, by1Month = 0;
    firstDate.forEach((childId, date) {
      if (!inMonth(date)) return;
      firsts++;
      final dob = dobById[childId];
      if (dob != null && !date.isAfter(DateTime(dob.year, dob.month + 1, dob.day))) by1Month++;
    });

    final referralsMade = referrals.where((r) => inMonth(r.date)).toList();
    final diagnosed = referrals.where((r) =>
        (r.outcome != null || r.status == 'tested' || r.status == 'resolved') &&
        inMonth(r.updatedAt ?? r.date));

    final completed = followups.where((f) => f.completed && inMonth(f.completedAt)).toList();

    return MonthlyReport(
      month: start,
      registered: registeredKids.length,
      screeningsTotal: monthScreenings.length,
      questionnaires: monthScreenings.where((s) => s.isQuestionnaire).length,
      boaTests: monthScreenings.where((s) => s.isBoa).length,
      childrenScreened: monthScreenings.map((s) => s.childId).toSet().length,
      pass: pass,
      monitor: monitor,
      refer: refer,
      firstScreenings: firsts,
      firstScreenedBy1Month: by1Month,
      referralsMade: referralsMade.length,
      diagnosesRecorded: diagnosed.length,
      hearingLossConfirmed: diagnosed.where((r) => r.outcome == ReferralOutcome.hearingLoss).length,
      visitsCompleted: completed.where((f) => f.outcome == null || f.outcome == VisitOutcome.done).length,
      visitsNotPossible: completed
          .where((f) => f.outcome == VisitOutcome.refused || f.outcome == VisitOutcome.moved)
          .length,
      visitsOverdue: followups.where((f) => !f.completed && f.visitDate.isBefore(cutoff)).length,
      villages: villages,
      referredChildIds: referralsMade.map((r) => r.childId).toList(),
    );
  }
}
