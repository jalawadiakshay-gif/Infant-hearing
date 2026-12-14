import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/clinical/monthly_report.dart';
import 'package:infant_hearing_app/core/utils/combine_latest.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/data/models/v2/referral.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/data/services/v2/child_lists.dart';
import 'package:infant_hearing_app/features/care/providers/care_provider.dart';

/// Babies the programme assigns to an ASHA worker (usually babies their
/// families registered): the model, the worker's list, and her report.
void main() {
  Child baby(String id, {String createdBy = 'parent1', String? asha, DateTime? created, DateTime? dob}) => Child(
        childId: id,
        name: 'Baby $id',
        dob: dob ?? DateTime(2026, 5, 1),
        gender: 'F',
        parentName: 'P',
        parentPhone: '9876543210',
        createdBy: createdBy,
        assignedAsha: asha,
        assignedAshaName: asha == null ? null : 'Sunita',
        assignedAshaPhone: asha == null ? null : '9876500000',
        createdAt: created,
      );

  group('Child model', () {
    test('reads the assignment written by the dashboard; blanks mean none', () {
      final c = Child.fromMap('c1', {
        'name': 'A',
        'dob': Timestamp.fromDate(DateTime(2026, 5, 1)),
        'createdBy': 'parent1',
        'assignedAsha': 'asha1',
        'assignedAshaName': ' Sunita ',
        'assignedAshaPhone': '9876500000',
      });
      expect((c.assignedAsha, c.assignedAshaName, c.assignedAshaPhone), ('asha1', 'Sunita', '9876500000'));
      expect(c.hasAssignedAsha, isTrue);

      final none = Child.fromMap('c2', {
        'name': 'B',
        'dob': Timestamp.fromDate(DateTime(2026, 5, 1)),
        'createdBy': 'parent1',
        'assignedAsha': '  ',
        'assignedAshaName': 42,
      });
      expect(none.assignedAsha, isNull);
      expect(none.assignedAshaName, isNull);
      expect(none.hasAssignedAsha, isFalse);
    });

    test('the app never writes the assignment (the rules would refuse it)', () {
      final data = baby('c1', asha: 'asha1').toFirestore();
      expect(data.keys.where((k) => k.startsWith('assigned')), isEmpty);
    });

    test('editing and copying keep the assignment', () {
      final c = baby('c1', asha: 'asha1');
      final edited = c.withEditedDetails(
        name: 'New',
        dob: c.dob,
        gender: 'M',
        parentName: 'P',
        parentPhone: '9876543210',
        village: null,
        rchId: null,
        birthWeight: null,
        gestationalAge: null,
        birthType: null,
        riskNicu: false,
        nicuDuration: null,
        hospitalName: null,
      );
      for (final x in [edited, c.copyWith(name: 'X')]) {
        expect((x.assignedAsha, x.assignedAshaName, x.assignedAshaPhone), ('asha1', 'Sunita', '9876500000'));
      }
    });

    test('who looks after a baby', () {
      final family = baby('c1', asha: 'asha1');
      expect(family.isAssignedTo('asha1'), isTrue);
      expect(family.isAssignedTo('asha2'), isFalse);
      // (Asked only for ASHA workers; a parent keeps their baby — see
      // baby_and_care_lists_test.dart.)
      expect(family.isGivenToAnotherWorker('asha1'), isFalse);

      final unassigned = baby('c2');
      expect(unassigned.isAssignedTo('parent1'), isFalse);

      final ashaOwn = baby('c3', createdBy: 'asha1');
      expect(ashaOwn.isAssignedTo('asha1'), isFalse, reason: 'registered by her, not assigned');
      expect(ashaOwn.isGivenToAnotherWorker('asha1'), isFalse);
      final moved = baby('c4', createdBy: 'asha1', asha: 'asha2');
      expect(moved.isGivenToAnotherWorker('asha1'), isTrue, reason: 'handed to another worker: no longer her work');
      expect(moved.isGivenToAnotherWorker('asha2'), isFalse);
      expect(moved.isAssignedTo('asha2'), isTrue,
          reason: 'an ASHA-registered baby moved to another worker is assigned too, so the list label must '
              'say "Assigned to you", not that the family registered it');
      expect(moved.isAssignedTo('asha1'), isFalse);
      // Assigned back to the worker who registered it: hers again.
      expect(baby('c5', createdBy: 'asha1', asha: 'asha1').isGivenToAnotherWorker('asha1'), isFalse);
    });
  });

  group('Visit credit', () {
    Followup f({required String owner, bool done = false, String? by}) => Followup(
          followupId: 'f',
          childId: 'c',
          ashaId: owner,
          visitDate: DateTime(2026, 6, 1),
          completed: done,
          completedBy: by,
        );

    test('a visit is the work of whoever closed it, else of its owner', () {
      expect(f(owner: 'parent1', done: true, by: 'asha1').isWorkOf('asha1'), isTrue);
      expect(f(owner: 'parent1', done: true, by: 'asha1').isWorkOf('parent1'), isFalse);
      expect(f(owner: 'asha1', done: true).isWorkOf('asha1'), isTrue, reason: 'older records');
      expect(f(owner: 'asha1').isWorkOf('asha1'), isTrue, reason: 'open visit');
      expect(f(owner: 'parent1').isWorkOf('asha1'), isFalse);
    });
  });

  group('The worker\'s list', () {
    test('own and assigned babies, each once, newest first', () {
      final own = (
        children: [baby('a', createdBy: 'asha1', created: DateTime(2026, 6, 1)), baby('b', createdBy: 'asha1', created: DateTime(2026, 6, 9))],
        fromCache: false,
      );
      final assigned = (
        children: [baby('c', asha: 'asha1', created: DateTime(2026, 6, 5)), baby('b', createdBy: 'asha1', created: DateTime(2026, 6, 9))],
        fromCache: true,
      );
      final merged = mergeOwnAndAssigned(own, assigned);
      expect(merged.children.map((c) => c.childId), ['b', 'c', 'a']);
      expect(merged.fromCache, isTrue, reason: 'complete only when both answers came from the server');
    });

    test('records without a date come first', () {
      final sorted = sortNewestFirst([baby('a', created: DateTime(2026, 1, 1)), baby('b')]);
      expect(sorted.map((c) => c.childId), ['b', 'a']);
    });

    test('visits and referrals of watched babies are merged, each once', () {
      final merged = mergeById<String>(['a', 'b'], [
        ['b', 'c'],
        ['d'],
      ], (x) => x);
      expect(merged, ['a', 'b', 'c', 'd']);
    });
  });

  group('combineLatest2', () {
    test('waits for both, then emits on every change', () async {
      final a = StreamController<int>();
      final b = StreamController<String>();
      final out = <String>[];
      final sub = combineLatest2<int, String, String>(a.stream, b.stream, (x, y) => '$x$y').listen(out.add);
      a.add(1);
      await pumpEventQueue();
      expect(out, isEmpty);
      b.add('x');
      a.add(2);
      b.add('y');
      await pumpEventQueue();
      expect(out, ['1x', '2x', '2y']);
      await sub.cancel();
      expect(a.hasListener || b.hasListener, isFalse, reason: 'cancelling stops both sources');
    });

    test('passes errors on', () async {
      final a = StreamController<int>();
      final b = StreamController<int>();
      final errors = <Object>[];
      final sub = combineLatest2<int, int, int>(a.stream, b.stream, (x, y) => x + y).listen(null, onError: errors.add);
      b.addError(StateError('denied'));
      await pumpEventQueue();
      expect(errors.single, isA<StateError>());
      await sub.cancel();
    });
  });

  group('Monthly report of a worker with assigned babies', () {
    final now = DateTime(2026, 6, 28);
    Screening scr(String id, String childId, DateTime date, String by, {String result = 'pass', String type = 'q'}) =>
        Screening(screeningId: id, childId: childId, conductedBy: by, type: type, result: result, date: date);
    Referral ref(String id, String childId, String owner, DateTime date) => Referral(
          referralId: id,
          childId: childId,
          ashaId: owner,
          screeningId: 's',
          reason: 'r',
          hospital: '',
          status: 'pending',
          date: date,
        );
    Followup visit(String id, String owner, {DateTime? closed, String? by, DateTime? date}) => Followup(
          followupId: id,
          childId: 'fam',
          ashaId: owner,
          visitDate: date ?? DateTime(2026, 6, 10),
          completed: closed != null,
          completedAt: closed,
          completedBy: by,
        );

    final children = [
      baby('own', createdBy: 'asha1', created: DateTime(2026, 6, 2), dob: DateTime(2026, 5, 25)),
      baby('fam', asha: 'asha1', created: DateTime(2026, 6, 3), dob: DateTime(2026, 6, 1)),
      baby('fam2', asha: 'asha1', created: DateTime(2026, 6, 4), dob: DateTime(2026, 6, 2)),
    ];

    test('only her own work counts', () {
      final report = MonthlyReport.compute(
        month: DateTime(2026, 6),
        children: children,
        // Her screenings: her own baby, and the two assigned babies.
        screenings: [
          scr('s1', 'own', DateTime(2026, 6, 5), 'asha1'),
          scr('s2', 'fam', DateTime(2026, 6, 20), 'asha1', type: 'boa', result: 'refer'),
          scr('s3', 'fam2', DateTime(2026, 6, 21), 'asha1'),
        ],
        // The family of 'fam' had already done the questionnaire itself.
        otherScreenings: [
          scr('p1', 'fam', DateTime(2026, 6, 6), 'parent1', result: 'refer'),
          scr('s2', 'fam', DateTime(2026, 6, 20), 'asha1', type: 'boa', result: 'refer'),
        ],
        referrals: [
          ref('r1', 'fam', 'asha1', DateTime(2026, 6, 20)),
          ref('r2', 'fam', 'parent1', DateTime(2026, 6, 7)), // the family's own BOA referral
        ],
        followups: [
          visit('v1', 'parent1', closed: DateTime(2026, 6, 20), by: 'asha1'), // she closed the family's visit
          visit('v2', 'parent1', closed: DateTime(2026, 6, 15), by: 'parent1'),
          visit('v3', 'parent1'), // the family's open, overdue visit
          visit('v4', 'asha1'), // her open, overdue visit
          visit('v5', 'asha1', closed: DateTime(2026, 6, 12)), // older record: no completedBy
        ],
        workerUid: 'asha1',
        now: now,
      );
      expect(report.registered, 1, reason: 'babies she registered');
      expect(report.screeningsTotal, 3);
      expect(report.firstScreenings, 2, reason: "'fam' was first screened by its family");
      expect(report.firstScreenedBy1Month, 2);
      expect(report.referralsMade, 1);
      expect(report.referredChildIds, ['fam']);
      expect(report.visitsCompleted, 2, reason: 'v1 (closed by her) and v5 (hers)');
      expect(report.visitsOverdue, 1, reason: 'only her own open visit');
    });

    test('without a worker everything counts, as before', () {
      final report = MonthlyReport.compute(
        month: DateTime(2026, 6),
        children: children,
        screenings: [scr('s1', 'own', DateTime(2026, 6, 5), 'asha1')],
        referrals: [ref('r2', 'fam', 'parent1', DateTime(2026, 6, 7))],
        followups: [visit('v3', 'parent1')],
        now: now,
      );
      expect(report.registered, 3);
      expect(report.referralsMade, 1);
      expect(report.visitsOverdue, 1);
    });
  });
}
