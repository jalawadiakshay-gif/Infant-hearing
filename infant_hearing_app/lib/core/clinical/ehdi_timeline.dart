import '../../data/models/v2/child.dart';
import '../../data/models/v2/referral.dart';
import 'result_level.dart';

/// State of one step of the EHDI "1-3-6" timeline.
enum EhdiState {
  /// Step completed.
  done,

  /// Needed and still within the recommended age.
  due,

  /// Needed and the recommended age has passed — act now.
  overdue,

  /// Depends on an earlier step (e.g. waiting for a repeat screening).
  waiting,

  /// Not required for this child (e.g. screening passed).
  notNeeded,
}

class EhdiStep {
  /// 1, 3 or 6 — the recommended age in months.
  final int targetMonths;
  final DateTime deadline;
  final EhdiState state;

  const EhdiStep({
    required this.targetMonths,
    required this.deadline,
    required this.state,
  });
}

/// Early Hearing Detection & Intervention goals (JCIH; adopted by India's
/// RBSK newborn screening programme):
///   * screening by 1 month,
///   * diagnostic audiology by 3 months for infants who do not pass,
///   * intervention by 6 months for infants with confirmed hearing loss.
///
/// Computed only from data the app has; when information is missing the step
/// is shown as [EhdiState.waiting] rather than guessed.
class EhdiTimeline {
  static List<EhdiStep> forChild(
    Child child, {
    List<Referral> referrals = const [],
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final dob = child.dob;
    DateTime ageMonths(int m) => DateTime(dob.year, dob.month + m, dob.day);
    EhdiState dueBy(DateTime deadline) => today.isAfter(deadline) ? EhdiState.overdue : EhdiState.due;

    final screened = child.lastScreeningDate != null;
    final level = ResultLevel.of(child.lastScreeningResult ?? child.status);

    // Diagnostic results recorded on the child's referrals (newest first).
    final sorted = [...referrals]..sort((a, b) => b.date.compareTo(a.date));
    final hearingLoss = sorted.any((r) => r.outcome == ReferralOutcome.hearingLoss);
    final normal = !hearingLoss && sorted.any((r) => r.outcome == ReferralOutcome.normal);
    final latestOutcome = sorted.isEmpty ? null : sorted.first.outcome;
    final repeatRequested = latestOutcome == ReferralOutcome.repeat;
    // Older records: "tested"/"resolved" without a recorded result.
    final testedWithoutResult = sorted.any(
        (r) => r.outcome == null && (r.status == 'tested' || r.status == 'resolved'));

    // ── 1. Screening by 1 month ────────────────────────────────────────────
    final d1 = ageMonths(1);
    final s1 = screened ? EhdiState.done : dueBy(d1);

    // ── 2. Diagnostic audiology by 3 months (only if referred) ────────────
    final d3 = ageMonths(3);
    EhdiState s3;
    if (hearingLoss || normal) {
      s3 = EhdiState.done;
    } else if (repeatRequested) {
      s3 = dueBy(d3);
    } else if (!screened) {
      s3 = EhdiState.waiting;
    } else if (testedWithoutResult) {
      s3 = EhdiState.done;
    } else {
      switch (level) {
        case ResultLevel.refer:
          s3 = dueBy(d3);
          break;
        case ResultLevel.monitor:
        case ResultLevel.pending:
          s3 = EhdiState.waiting;
          break;
        case ResultLevel.pass:
          s3 = EhdiState.notNeeded;
          break;
      }
    }

    // ── 3. Intervention by 6 months (only if hearing loss is confirmed) ────
    final d6 = ageMonths(6);
    EhdiState s6;
    if (hearingLoss) {
      final carePlanInPlace = sorted.any(
          (r) => r.outcome == ReferralOutcome.hearingLoss && r.status == 'resolved');
      s6 = carePlanInPlace ? EhdiState.done : dueBy(d6);
    } else if (normal || s3 == EhdiState.notNeeded) {
      s6 = EhdiState.notNeeded;
    } else if (testedWithoutResult && sorted.any((r) => r.status == 'resolved')) {
      s6 = EhdiState.done;
    } else {
      s6 = EhdiState.waiting;
    }

    return [
      EhdiStep(targetMonths: 1, deadline: d1, state: s1),
      EhdiStep(targetMonths: 3, deadline: d3, state: s3),
      EhdiStep(targetMonths: 6, deadline: d6, state: s6),
    ];
  }
}
