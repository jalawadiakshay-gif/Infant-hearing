import '../../data/models/v2/child.dart';
import '../../data/models/v2/followup.dart';
import '../../data/models/v2/referral.dart';
import '../clinical/hearing_milestones.dart';
import '../clinical/work_alerts.dart';

/// What a notification is about. Each category is its own Android channel and
/// has its own switch in Profile.
enum ReminderCategory { care, referrals, milestones, work, uploads }

/// The switches each role sees in Profile.
const parentReminderCategories = [
  ReminderCategory.care,
  ReminderCategory.referrals,
  ReminderCategory.milestones,
  ReminderCategory.uploads,
];
const ashaReminderCategories = [ReminderCategory.work, ReminderCategory.uploads];

/// Screens a notification can open (mapped to real routes by the app shell).
abstract class ReminderRoute {
  static const babyRecord = 'baby';
  static const milestones = 'milestones';
  static const workAlerts = 'alerts';
  static const monthlyReport = 'monthly-report';
  static const home = 'home';
}

/// Looks up a translated string (AppLocalizations.tr).
typedef Translate = String Function(String key, [Map<String, Object?> args]);

/// One reminder to show at [at] (local time).
class PlannedReminder {
  const PlannedReminder({
    required this.key,
    required this.category,
    required this.at,
    required this.title,
    required this.body,
    required this.route,
    this.childId,
    this.priority = 0,
  });

  /// Stable identity, e.g. "visit-day:<followupId>". Re-planning with the same
  /// key replaces the earlier notification instead of adding another.
  final String key;
  final ReminderCategory category;
  final DateTime at;
  final String title;
  final String body;
  final String route;
  final String? childId;

  /// When one baby has several reminders on the same day, only the highest
  /// priority one is kept.
  final int priority;
}

class ReminderInputs {
  const ReminderInputs({
    required this.isAsha,
    required this.children,
    required this.followups,
    required this.referrals,
    required this.now,
    this.pendingUploads = 0,
  });

  final bool isAsha;
  final List<Child> children;
  final List<Followup> followups;
  final List<Referral> referrals;
  final DateTime now;

  /// Screenings whose PDF report / video is still waiting to upload.
  final int pendingUploads;
}

/// Counts in the ASHA worker's morning summary.
class DigestCounts {
  const DigestCounts({required this.visitsToday, required this.overdueVisits, required this.toScreen, required this.hospital});
  final int visitsToday;
  final int overdueVisits;
  final int toScreen;
  final int hospital;
  bool get isEmpty => visitsToday + overdueVisits + toScreen + hospital == 0;
}

/// Decides which reminders to show, and when — from the data already on the
/// phone. Pure logic (no plugin), so every rule is unit-tested.
///
/// Principles:
/// * Only what needs action, tied to the EHDI 1-3-6 goals: screen by 1 month,
///   hospital test by 3 months, support by 6 months.
/// * Daytime only (08:30–18:00), never more than one per baby per day.
/// * ASHA workers get one morning summary instead of one alert per baby.
/// * Everything stops by itself: the plan is rebuilt whenever data changes.
class ReminderPlanner {
  ReminderPlanner._();

  // Times of day (hour, minute). All between 08:30 and 18:00.
  static const digestTime = (8, 30);
  static const visitDayTime = (9, 0);
  static const morningTime = (10, 0);
  static const milestoneTime = (11, 0);
  static const reportTime = (16, 0);
  static const eveningTime = (17, 30);
  static const uploadEveningTime = (18, 0);

  /// iOS keeps at most 64 pending local notifications per app.
  static const maxScheduled = 60;
  static const horizon = Duration(days: 60);
  static const milestoneHorizon = Duration(days: 400);

  /// Hospital referral reminders: days after the referral while it is pending.
  static const referralReminderDays = [3, 10, 17];

  /// Reminders after the 1-month screening goal: days after it.
  static const lateScreeningDays = [1, 8, 15];

  static List<PlannedReminder> plan(ReminderInputs input, Translate t) {
    final all = <PlannedReminder>[];
    if (input.isAsha) {
      _ashaWork(input, t, all);
    } else {
      _parentCare(input, t, all);
    }
    _uploads(input, t, all);
    return _finish(all, input.now);
  }

  // ── Parents ─────────────────────────────────────────────────────────────────

  static void _parentCare(ReminderInputs input, Translate t, List<PlannedReminder> out) {
    final byId = {for (final c in input.children) c.childId: c};
    String nameOf(Child c) => c.name.trim().isEmpty ? t('aChild') : c.name.trim();

    // 1. The first hearing check (goal: before 1 month of age).
    for (final c in input.children) {
      if (c.lastScreeningDate != null) continue;
      final dob = _day(c.dob);
      if (input.now.isAfter(_addMonths(dob, 12))) continue; // no nagging about older babies
      final goal = _addMonths(dob, 1);
      final name = nameOf(c);
      final registered = _day(c.createdAt ?? input.now);
      final nudge = _plusDays(registered, 2);
      final early = nudge.isBefore(goal);
      out.add(PlannedReminder(
        key: 'first-screen:${c.childId}',
        category: ReminderCategory.care,
        at: _at(nudge, morningTime),
        title: t(early ? 'nFirstScreenTitle' : 'nScreenLateTitle', {'name': name}),
        body: t(early ? 'nFirstScreenBody' : 'nScreenLateBody'),
        route: ReminderRoute.babyRecord,
        childId: c.childId,
        priority: 3,
      ));
      out.add(PlannedReminder(
        key: 'screen-soon:${c.childId}',
        category: ReminderCategory.care,
        at: _at(_plusDays(dob, 21), morningTime),
        title: t('nScreenSoonTitle', {'name': name}),
        body: t('nScreenSoonBody'),
        route: ReminderRoute.babyRecord,
        childId: c.childId,
        priority: 3,
      ));
      for (var i = 0; i < lateScreeningDays.length; i++) {
        out.add(PlannedReminder(
          key: 'screen-late:${c.childId}:$i',
          category: ReminderCategory.care,
          at: _at(_plusDays(goal, lateScreeningDays[i]), morningTime),
          title: t('nScreenLateTitle', {'name': name}),
          body: t('nScreenLateBody'),
          route: ReminderRoute.babyRecord,
          childId: c.childId,
          priority: 3,
        ));
      }
    }

    // 2. Visits and re-checks: the evening before, the morning of, and once
    //    when two days late. Hospital-visit checks are skipped while the
    //    referral is still waiting — the referral reminders cover it.
    final waitingReferral = {
      for (final r in input.referrals)
        if (r.status == 'pending' && r.outcome == null) r.childId,
    };
    for (final f in input.followups) {
      if (f.completed) continue;
      final c = byId[f.childId];
      if (c == null) continue;
      if (f.purpose == FollowupPurpose.audiology && waitingReferral.contains(f.childId)) continue;
      final day = _day(f.visitDate);
      final purpose = t(purposeKey(f.purpose));
      final name = nameOf(c);
      out.add(PlannedReminder(
        key: 'visit-eve:${f.followupId}',
        category: ReminderCategory.care,
        at: _at(_plusDays(day, -1), eveningTime),
        title: t('nVisitTomorrowTitle', {'purpose': purpose}),
        body: t('nVisitBody', {'name': name}),
        route: ReminderRoute.babyRecord,
        childId: c.childId,
        priority: 4,
      ));
      out.add(PlannedReminder(
        key: 'visit-day:${f.followupId}',
        category: ReminderCategory.care,
        at: _at(day, visitDayTime),
        title: t('nVisitTodayTitle', {'purpose': purpose}),
        body: t('nVisitBody', {'name': name}),
        route: ReminderRoute.babyRecord,
        childId: c.childId,
        priority: 5,
      ));
      out.add(PlannedReminder(
        key: 'visit-late:${f.followupId}',
        category: ReminderCategory.care,
        at: _at(_plusDays(day, 2), morningTime),
        title: t('nVisitLateTitle', {'purpose': purpose}),
        body: t('nVisitLateBody', {'name': name}),
        route: ReminderRoute.babyRecord,
        childId: c.childId,
        priority: 4,
      ));
    }

    // 3. Hospital hearing test (goal: before 3 months) and early support
    //    after confirmed hearing loss (goal: before 6 months).
    for (final r in input.referrals) {
      final c = byId[r.childId];
      if (c == null) continue;
      final name = nameOf(c);
      if (r.status == 'pending' && r.outcome == null) {
        final base = _day(r.date);
        final goal = _addMonths(_day(c.dob), 3);
        for (var i = 0; i < referralReminderDays.length; i++) {
          final day = _plusDays(base, referralReminderDays[i]);
          out.add(PlannedReminder(
            key: 'referral:${r.referralId}:$i',
            category: ReminderCategory.referrals,
            at: _at(day, morningTime),
            title: t('nReferralTitle', {'name': name}),
            body: day.isBefore(goal) ? t('nReferralBody', {'date': numericDate(goal)}) : t('nReferralLateBody'),
            route: ReminderRoute.babyRecord,
            childId: c.childId,
            priority: 6,
          ));
        }
      }
      if (r.outcome == ReferralOutcome.hearingLoss && r.status != 'resolved') {
        out.add(PlannedReminder(
          key: 'support:${r.referralId}',
          category: ReminderCategory.referrals,
          at: _at(_plusDays(_day(r.updatedAt ?? r.date), 7), morningTime),
          title: t('nSupportTitle', {'name': name}),
          body: t('nSupportBody'),
          route: ReminderRoute.babyRecord,
          childId: c.childId,
          priority: 6,
        ));
      }
    }

    // 4. Hearing milestones: when the baby enters a new age band.
    for (final c in input.children) {
      final dob = _day(c.dob);
      for (final band in HearingMilestones.bands) {
        if (band.fromMonths == 0) continue;
        out.add(PlannedReminder(
          key: 'milestone:${c.childId}:${band.fromMonths}',
          category: ReminderCategory.milestones,
          at: _at(_addMonths(dob, band.fromMonths), milestoneTime),
          title: t('nMilestoneTitle', {'name': nameOf(c), 'months': band.fromMonths}),
          body: t('nMilestoneBody'),
          route: ReminderRoute.milestones,
          childId: c.childId,
          priority: 1,
        ));
      }
    }
  }

  // ── ASHA workers ────────────────────────────────────────────────────────────

  static void _ashaWork(ReminderInputs input, Translate t, List<PlannedReminder> out) {
    if (input.children.isEmpty) return;
    final today = _day(input.now);

    // One summary each morning for the next three mornings, only when there
    // is something to do. The counts match the in-app alerts list.
    var slots = 0;
    var lastSlot = today;
    for (var i = 0; slots < 3 && i < 4; i++) {
      final day = _plusDays(today, i);
      final at = _at(day, digestTime);
      if (!at.isAfter(input.now)) continue;
      slots++;
      lastSlot = day;
      final n = digestCounts(input, at);
      final parts = [
        if (n.visitsToday > 0) t('nDailyVisits', {'n': n.visitsToday}),
        if (n.overdueVisits > 0) t('nDailyOverdue', {'n': n.overdueVisits}),
        if (n.toScreen > 0) t('nDailyScreen', {'n': n.toScreen}),
        if (n.hospital > 0) t('nDailyHospital', {'n': n.hospital}),
      ];
      if (parts.isEmpty) continue;
      out.add(PlannedReminder(
        key: 'daily:${_ymd(day)}',
        category: ReminderCategory.work,
        at: at,
        title: t('nDailyTitle'),
        body: parts.join(' · '),
        route: ReminderRoute.workAlerts,
      ));
    }

    // If the app is not opened, the summaries above run out: ask to open it.
    out.add(PlannedReminder(
      key: 'asha-stale',
      category: ReminderCategory.work,
      at: _at(_plusDays(lastSlot, 1), digestTime),
      title: t('nStaleTitle'),
      body: t('nStaleBody'),
      route: ReminderRoute.home,
    ));

    // Monthly report: the last day of the month, afternoon.
    var lastDay = DateTime(today.year, today.month + 1, 0);
    if (!_at(lastDay, reportTime).isAfter(input.now)) lastDay = DateTime(today.year, today.month + 2, 0);
    out.add(PlannedReminder(
      key: 'monthly-report:${lastDay.year}-${lastDay.month}',
      category: ReminderCategory.work,
      at: _at(lastDay, reportTime),
      title: t('nMonthlyTitle'),
      body: t('nMonthlyBody'),
      route: ReminderRoute.monthlyReport,
    ));
  }

  /// What the ASHA worker's summary at [at] contains.
  static DigestCounts digestCounts(ReminderInputs input, DateTime at) {
    final alerts = WorkAlerts.compute(
      children: input.children,
      openFollowups: input.followups.where((f) => !f.completed).toList(),
      referrals: input.referrals,
      now: at,
    );
    final day = _day(at);
    final hospitalKinds = {AlertKind.referralStale, AlertKind.diagnosisOverdue, AlertKind.interventionOverdue};
    return DigestCounts(
      visitsToday: alerts.where((a) => a.kind == AlertKind.visitToday).length,
      overdueVisits: alerts.where((a) => a.kind == AlertKind.visitOverdue).length,
      // Never screened and at least 3 weeks old: screen before 1 month.
      toScreen: input.children
          .where((c) => c.lastScreeningDate == null && !day.isBefore(_plusDays(_day(c.dob), 21)))
          .length,
      hospital: {for (final a in alerts) if (hospitalKinds.contains(a.kind)) a.childId}.length,
    );
  }

  // ── Both ────────────────────────────────────────────────────────────────────

  /// Reports and videos only upload while the app runs online — remind the
  /// user so the doctor receives the PDF reports.
  static void _uploads(ReminderInputs input, Translate t, List<PlannedReminder> out) {
    if (input.pendingUploads <= 0) return;
    final earliest = input.now.add(const Duration(hours: 4));
    final day = _day(earliest);
    final morning = _at(day, morningTime);
    final evening = _at(day, uploadEveningTime);
    final at = !earliest.isAfter(morning)
        ? morning
        : !earliest.isAfter(evening)
            ? evening
            : _at(_plusDays(day, 1), morningTime);
    out.add(PlannedReminder(
      key: 'uploads',
      category: ReminderCategory.uploads,
      at: at,
      title: t('nUploadsTitle', {'n': input.pendingUploads}),
      body: t('nUploadsBody'),
      route: ReminderRoute.home,
    ));
  }

  static List<PlannedReminder> _finish(List<PlannedReminder> all, DateTime now) {
    final upcoming = all.where((r) {
      if (!r.at.isAfter(now)) return false;
      final limit = r.category == ReminderCategory.milestones ? milestoneHorizon : horizon;
      return r.at.isBefore(now.add(limit));
    });

    // One reminder per baby per day: the most important one.
    final perBabyDay = <String, PlannedReminder>{};
    final others = <PlannedReminder>[];
    for (final r in upcoming) {
      final childId = r.childId;
      if (childId == null) {
        others.add(r);
        continue;
      }
      final slot = '$childId|${_ymd(r.at)}';
      final current = perBabyDay[slot];
      if (current == null || r.priority > current.priority) perBabyDay[slot] = r;
    }
    final result = [...perBabyDay.values, ...others]..sort((a, b) => a.at.compareTo(b.at));
    return result.take(maxScheduled).toList();
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  /// Notification wording for a follow-up purpose (written for families).
  static String purposeKey(String? purpose) => switch (purpose) {
        FollowupPurpose.repeatQuestionnaire => 'nPurposeRepeatQ',
        FollowupPurpose.boa => 'nPurposeBoa',
        FollowupPurpose.repeatBoa => 'nPurposeRepeatBoa',
        FollowupPurpose.audiology => 'nPurposeAudiology',
        _ => 'nPurposeGeneral',
      };

  /// dd/MM/yyyy — understood in every language the app supports.
  static String numericDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _plusDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);
  static DateTime _addMonths(DateTime d, int months) => DateTime(d.year, d.month + months, d.day);
  static DateTime _at(DateTime day, (int, int) time) => DateTime(day.year, day.month, day.day, time.$1, time.$2);
  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
