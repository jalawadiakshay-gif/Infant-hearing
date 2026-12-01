import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/notifications/reminder_planner.dart';
import 'package:infant_hearing_app/core/services/notification_service.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/data/models/v2/referral.dart';

Child child({
  String id = 'c1',
  String name = 'Asha',
  required DateTime dob,
  DateTime? created,
  DateTime? screened,
  String? result,
  String? type,
}) =>
    Child(
      childId: id,
      name: name,
      dob: dob,
      gender: 'F',
      parentName: 'Parent',
      parentPhone: '9876543210',
      createdBy: 'u1',
      createdAt: created,
      lastScreeningDate: screened,
      lastScreeningResult: result,
      lastScreeningType: type,
      status: result,
    );

Followup visit({
  String id = 'f1',
  String childId = 'c1',
  required DateTime date,
  String purpose = FollowupPurpose.repeatQuestionnaire,
  bool completed = false,
}) =>
    Followup(followupId: id, childId: childId, ashaId: 'u1', visitDate: date, purpose: purpose, completed: completed);

Referral referral({
  String id = 'r1',
  String childId = 'c1',
  required DateTime date,
  String status = 'pending',
  String? outcome,
  DateTime? updated,
}) =>
    Referral(
      referralId: id,
      childId: childId,
      ashaId: 'u1',
      screeningId: 's1',
      reason: 'BOA refer',
      hospital: '',
      status: status,
      date: date,
      outcome: outcome,
      updatedAt: updated,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = <String, AppLocalizations>{};

  setUpAll(() async {
    for (final code in ['en', 'hi', 'kn', 'mr']) {
      final l = AppLocalizations(Locale(code));
      await l.load();
      l10n[code] = l;
    }
  });

  List<PlannedReminder> parent(DateTime now, {List<Child>? children, List<Followup>? visits, List<Referral>? referrals, String lang = 'en'}) =>
      ReminderPlanner.plan(
        ReminderInputs(isAsha: false, children: children ?? [], followups: visits ?? [], referrals: referrals ?? [], now: now),
        l10n[lang]!.tr,
      );

  PlannedReminder byKey(List<PlannedReminder> plan, String key) => plan.firstWhere((r) => r.key == key);
  Set<String> keys(List<PlannedReminder> plan) => plan.map((r) => r.key).toSet();

  group('parents', () {
    test('newborn not yet screened: a nudge after registration, at 3 weeks, then after 1 month', () {
      final plan = parent(DateTime(2026, 6, 3, 9, 30), children: [child(dob: DateTime(2026, 6, 1), created: DateTime(2026, 6, 2))]);
      final first = byKey(plan, 'first-screen:c1');
      expect(first.at, DateTime(2026, 6, 4, 10));
      expect(first.title, 'Start the hearing check for Asha');
      expect(first.category, ReminderCategory.care);
      expect(first.route, ReminderRoute.babyRecord);
      expect(byKey(plan, 'screen-soon:c1').at, DateTime(2026, 6, 22, 10));
      expect(byKey(plan, 'screen-soon:c1').title, 'Asha is 3 weeks old');
      expect(byKey(plan, 'screen-late:c1:0').at, DateTime(2026, 7, 2, 10));
      expect(byKey(plan, 'screen-late:c1:1').at, DateTime(2026, 7, 9, 10));
      expect(byKey(plan, 'screen-late:c1:2').at, DateTime(2026, 7, 16, 10));
      expect(byKey(plan, 'screen-late:c1:0').title, 'Asha still needs a hearing check');
    });

    test('a baby registered after 1 month gets the "still needs a check" wording', () {
      final plan = parent(DateTime(2026, 6, 3, 9, 30), children: [child(dob: DateTime(2026, 4, 1), created: DateTime(2026, 6, 2))]);
      expect(byKey(plan, 'first-screen:c1').title, 'Asha still needs a hearing check');
    });

    test('a screened baby gets no screening reminders, only milestones', () {
      final plan = parent(DateTime(2026, 6, 3, 9, 30),
          children: [child(dob: DateTime(2026, 5, 1), screened: DateTime(2026, 5, 20), result: 'pass', type: 'q')]);
      expect(plan.where((r) => r.key.contains('screen')), isEmpty);
      expect(keys(plan), containsAll(['milestone:c1:4', 'milestone:c1:7', 'milestone:c1:13']));
      final m = byKey(plan, 'milestone:c1:4');
      expect(m.at, DateTime(2026, 9, 1, 11));
      expect(m.title, 'Asha is 4 months old');
      expect(m.route, ReminderRoute.milestones);
    });

    test('visit: the evening before, the morning of, and once when two days late', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 4, 1), screened: DateTime(2026, 5, 15), result: 'monitor', type: 'q')],
          visits: [visit(date: DateTime(2026, 6, 15))]);
      expect(byKey(plan, 'visit-eve:f1').at, DateTime(2026, 6, 14, 17, 30));
      expect(byKey(plan, 'visit-eve:f1').title, 'Tomorrow: Hearing questionnaire again');
      expect(byKey(plan, 'visit-day:f1').at, DateTime(2026, 6, 15, 9));
      expect(byKey(plan, 'visit-day:f1').body, 'For Asha. Open the app for details.');
      expect(byKey(plan, 'visit-late:f1').at, DateTime(2026, 6, 17, 10));
      expect(byKey(plan, 'visit-late:f1').title, 'Overdue: Hearing questionnaire again');
    });

    test('completed visits and visits of babies not on this phone are not reminded', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 4, 1), screened: DateTime(2026, 5, 15), result: 'monitor', type: 'q')],
          visits: [
            visit(id: 'done', date: DateTime(2026, 6, 15), completed: true),
            visit(id: 'other', childId: 'someone-else', date: DateTime(2026, 6, 15)),
          ]);
      expect(plan.where((r) => r.key.startsWith('visit')), isEmpty);
    });

    test('hospital referral: day 3, 10 and 17 while pending, with the 3-month goal date', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 4, 20), screened: DateTime(2026, 6, 5), result: 'refer', type: 'boa')],
          referrals: [referral(date: DateTime(2026, 6, 5))]);
      expect(keys(plan), isNot(contains('referral:r1:0')), reason: 'day 3 (8 June) has passed');
      final second = byKey(plan, 'referral:r1:1');
      expect(second.at, DateTime(2026, 6, 15, 10));
      expect(second.title, 'Hospital hearing test for Asha');
      expect(second.body, contains('20/07/2026'));
      expect(second.category, ReminderCategory.referrals);
      expect(byKey(plan, 'referral:r1:2').at, DateTime(2026, 6, 22, 10));
    });

    test('after the 3-month goal the referral reminder asks for the test as soon as possible', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 2, 1), screened: DateTime(2026, 6, 5), result: 'refer', type: 'boa')],
          referrals: [referral(date: DateTime(2026, 6, 5))]);
      expect(byKey(plan, 'referral:r1:1').body, 'Please book the OAE / ABR test as soon as possible.');
    });

    test('no referral reminders once the appointment is fixed', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 4, 20), screened: DateTime(2026, 6, 5), result: 'refer', type: 'boa')],
          referrals: [referral(date: DateTime(2026, 6, 5), status: 'scheduled')]);
      expect(plan.where((r) => r.key.startsWith('referral')), isEmpty);
    });

    test('the hospital-visit check is skipped while the referral is still waiting', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 4, 20), screened: DateTime(2026, 6, 5), result: 'refer', type: 'boa')],
          referrals: [referral(date: DateTime(2026, 6, 5))],
          visits: [visit(date: DateTime(2026, 6, 19), purpose: FollowupPurpose.audiology)]);
      expect(plan.where((r) => r.key.startsWith('visit')), isEmpty);
    });

    test('hearing loss without support: one reminder a week after the result', () {
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 3, 1), screened: DateTime(2026, 4, 1), result: 'refer', type: 'boa')],
          referrals: [referral(date: DateTime(2026, 4, 2), status: 'tested', outcome: ReferralOutcome.hearingLoss, updated: DateTime(2026, 6, 8))]);
      final s = byKey(plan, 'support:r1');
      expect(s.at, DateTime(2026, 6, 15, 10));
      expect(s.title, 'Next step for Asha: early support');
    });

    test('one reminder per baby per day: the most important one', () {
      // Referral day 10 falls on the day the baby turns 4 months.
      final plan = parent(DateTime(2026, 6, 10, 9, 30),
          children: [child(dob: DateTime(2026, 2, 15), screened: DateTime(2026, 6, 5), result: 'refer', type: 'boa')],
          referrals: [referral(date: DateTime(2026, 6, 5))]);
      final onDay = plan.where((r) => r.at.year == 2026 && r.at.month == 6 && r.at.day == 15).toList();
      expect(onDay.map((r) => r.key), ['referral:r1:1']);
    });
  });

  group('ASHA workers', () {
    final children = [
      child(id: 'visitToday', name: 'A', dob: DateTime(2026, 3, 1), screened: DateTime(2026, 5, 1), result: 'monitor', type: 'q'),
      child(id: 'overdue', name: 'B', dob: DateTime(2026, 3, 1), screened: DateTime(2026, 5, 1), result: 'monitor', type: 'q'),
      child(id: 'newborn', name: 'C', dob: DateTime(2026, 5, 15)), // 26 days old, not screened
      child(id: 'referred', name: 'D', dob: DateTime(2026, 4, 20), screened: DateTime(2026, 5, 20), result: 'refer', type: 'boa'),
    ];
    final visits = [
      visit(id: 'v1', childId: 'visitToday', date: DateTime(2026, 6, 10)),
      visit(id: 'v2', childId: 'overdue', date: DateTime(2026, 6, 7)),
    ];
    final referrals = [referral(childId: 'referred', date: DateTime(2026, 5, 20))]; // waiting 21 days

    List<PlannedReminder> asha(DateTime now, {List<Child>? kids, List<Followup>? fu, List<Referral>? refs, String lang = 'en'}) =>
        ReminderPlanner.plan(
          ReminderInputs(isAsha: true, children: kids ?? children, followups: fu ?? visits, referrals: refs ?? referrals, now: now),
          l10n[lang]!.tr,
        );

    test('one morning summary with the counts of the alerts list', () {
      final plan = asha(DateTime(2026, 6, 10, 7));
      final today = byKey(plan, 'daily:2026-06-10');
      expect(today.at, DateTime(2026, 6, 10, 8, 30));
      expect(today.title, 'Your work today');
      expect(today.body, 'Visits today: 1 · Overdue visits: 1 · Babies to screen: 1 · Hospital follow-ups: 1');
      expect(today.route, ReminderRoute.workAlerts);
      // Tomorrow today's visit counts as overdue (nothing is marked done yet).
      expect(byKey(plan, 'daily:2026-06-11').body, 'Overdue visits: 2 · Babies to screen: 1 · Hospital follow-ups: 1');
      // ASHA workers get no per-baby reminders.
      expect(plan.where((r) => r.childId != null), isEmpty);
    });

    test('after three summaries: a reminder to open the app; plus the monthly report', () {
      final plan = asha(DateTime(2026, 6, 10, 9));
      expect(keys(plan), containsAll(['daily:2026-06-11', 'daily:2026-06-12', 'daily:2026-06-13']));
      expect(byKey(plan, 'asha-stale').at, DateTime(2026, 6, 14, 8, 30));
      final report = byKey(plan, 'monthly-report:2026-6');
      expect(report.at, DateTime(2026, 6, 30, 16));
      expect(report.route, ReminderRoute.monthlyReport);
    });

    test('a day with nothing to do has no summary', () {
      final calm = [child(id: 'ok', name: 'E', dob: DateTime(2026, 1, 1), screened: DateTime(2026, 2, 1), result: 'pass', type: 'q')];
      final plan = asha(DateTime(2026, 6, 10, 7), kids: calm, fu: [], refs: []);
      expect(plan.where((r) => r.key.startsWith('daily')), isEmpty);
      expect(keys(plan), containsAll(['asha-stale', 'monthly-report:2026-6']));
    });

    test('the monthly report moves to next month once this one has passed', () {
      final plan = asha(DateTime(2026, 6, 30, 17));
      expect(byKey(plan, 'monthly-report:2026-7').at, DateTime(2026, 7, 31, 16));
    });

    test('no children yet: nothing to remind', () {
      expect(asha(DateTime(2026, 6, 10, 7), kids: [], fu: [], refs: []), isEmpty);
    });
  });

  group('both roles', () {
    List<PlannedReminder> uploads(DateTime now) => ReminderPlanner.plan(
          ReminderInputs(isAsha: false, children: const [], followups: const [], referrals: const [], now: now, pendingUploads: 3),
          l10n['en']!.tr,
        );

    test('uploads waiting: at the next 10:00 or 18:00 that is at least 4 hours away', () {
      expect(byKey(uploads(DateTime(2026, 6, 10, 5)), 'uploads').at, DateTime(2026, 6, 10, 10));
      expect(byKey(uploads(DateTime(2026, 6, 10, 9, 30)), 'uploads').at, DateTime(2026, 6, 10, 18));
      expect(byKey(uploads(DateTime(2026, 6, 10, 15)), 'uploads').at, DateTime(2026, 6, 11, 10));
      expect(byKey(uploads(DateTime(2026, 6, 10, 15)), 'uploads').title, 'Screenings waiting to upload: 3');
    });

    test('daytime only, sorted, and never more than 60 at once', () {
      final many = [
        for (var i = 0; i < 40; i++) child(id: 'c$i', name: 'Baby $i', dob: DateTime(2026, 6, 1), created: DateTime(2026, 6, 2)),
      ];
      final plan = parent(DateTime(2026, 6, 3, 9, 30), children: many);
      expect(plan.length, ReminderPlanner.maxScheduled);
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
      }
      for (final r in plan) {
        final minutes = r.at.hour * 60 + r.at.minute;
        expect(minutes, inInclusiveRange(8 * 60 + 30, 18 * 60), reason: r.key);
      }
    });

    test('every reminder text is translated, in all four languages', () {
      final now = DateTime(2026, 6, 10, 7);
      final kids = [
        child(id: 'n', name: 'Ravi', dob: DateTime(2026, 6, 1), created: DateTime(2026, 6, 9)),
        child(id: 'm', name: 'Meera', dob: DateTime(2026, 4, 20), screened: DateTime(2026, 6, 5), result: 'refer', type: 'boa'),
        child(id: 'h', name: 'Kiran', dob: DateTime(2026, 3, 1), screened: DateTime(2026, 4, 1), result: 'refer', type: 'boa'),
        child(id: 'p', name: 'Arjun', dob: DateTime(2026, 4, 1), screened: DateTime(2026, 5, 15), result: 'monitor', type: 'q'),
      ];
      final fu = [
        for (final p in [FollowupPurpose.repeatQuestionnaire, FollowupPurpose.boa, FollowupPurpose.repeatBoa, FollowupPurpose.general])
          visit(id: p, childId: 'p', date: DateTime(2026, 6, 20 + FollowupPurpose.general.length - p.length), purpose: p),
      ];
      final refs = [
        referral(id: 'r-m', childId: 'm', date: DateTime(2026, 6, 5)),
        referral(id: 'r-h', childId: 'h', date: DateTime(2026, 4, 2), status: 'tested', outcome: ReferralOutcome.hearingLoss, updated: DateTime(2026, 6, 8)),
      ];
      for (final lang in ['en', 'hi', 'kn', 'mr']) {
        final t = l10n[lang]!.tr;
        final plans = [
          ReminderPlanner.plan(ReminderInputs(isAsha: false, children: kids, followups: fu, referrals: refs, now: now, pendingUploads: 2), t),
          ReminderPlanner.plan(ReminderInputs(isAsha: true, children: kids, followups: fu, referrals: refs, now: now, pendingUploads: 2), t),
        ];
        final all = plans.expand((p) => p).toList();
        expect(all.length, greaterThan(10));
        for (final r in all) {
          for (final text in [r.title, r.body]) {
            expect(text, isNot(contains('{')), reason: '$lang ${r.key}: $text');
            expect(RegExp(r'^(n|ch)[A-Z][A-Za-z]+$').hasMatch(text), isFalse, reason: '$lang ${r.key}: untranslated');
          }
        }
        if (lang != 'en') {
          // The texts really are in the chosen language, not English.
          expect(all.where((r) => r.title == l10n['en']!.tr('nDailyTitle')), isEmpty, reason: lang);
        }
      }
    });
  });

  group('notification service helpers', () {
    test('notification IDs are stable across app starts', () {
      expect(NotificationService.idFor('visit-day:abc'), 1695521921);
      expect(NotificationService.idFor('daily:2026-06-10'), 1522246175);
      expect(NotificationService.idFor('uploads'), 870066429);
    });

    test('a tapped notification opens the planned screen', () {
      final r = PlannedReminder(
        key: 'visit-day:f1',
        category: ReminderCategory.care,
        at: DateTime(2026, 6, 15, 9),
        title: 'Today',
        body: 'For Asha',
        route: ReminderRoute.babyRecord,
        childId: 'c1',
      );
      final tap = NotificationTap.tryParse(NotificationService.encodePayload(r))!;
      expect(tap.route, ReminderRoute.babyRecord);
      expect(tap.childId, 'c1');
      expect(NotificationTap.tryParse('not json'), isNull);
      expect(NotificationTap.tryParse(null), isNull);
    });

    test('the payload changes when the time or text changes (so it is rescheduled)', () {
      PlannedReminder at(DateTime when, String body) => PlannedReminder(
          key: 'k', category: ReminderCategory.care, at: when, title: 'T', body: body, route: ReminderRoute.home);
      final a = NotificationService.encodePayload(at(DateTime(2026, 6, 15, 9), 'x'));
      expect(NotificationService.encodePayload(at(DateTime(2026, 6, 15, 9), 'x')), a);
      expect(NotificationService.encodePayload(at(DateTime(2026, 6, 16, 9), 'x')), isNot(a));
      expect(NotificationService.encodePayload(at(DateTime(2026, 6, 15, 9), 'y')), isNot(a));
    });
  });
}
