import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/data/models/v2/referral.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/data/services/v2/app_firestore_service.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/care/providers/care_provider.dart';

/// The parts of the Firestore service the two providers use, without Firebase.
class _FakeFs implements AppFirestoreService {
  /// One controller per watchChildren call, by user.
  final lists = <String, StreamController<ChildrenSnapshot>>{};

  /// Per-baby streams being listened to right now ('fu:c1', 'ref:c1', 'scr:c1').
  final listening = <String>{};

  @override
  Stream<ChildrenSnapshot> watchChildren(String uid, {bool includeAssigned = false}) =>
      (lists[uid] = StreamController<ChildrenSnapshot>()).stream;

  Stream<List<T>> _perChild<T>(String key) {
    late final StreamController<List<T>> c;
    c = StreamController<List<T>>(
      onListen: () {
        listening.add(key);
        c.add(<T>[]);
      },
      onCancel: () => listening.remove(key),
    );
    return c.stream;
  }

  @override
  Stream<List<Followup>> getFollowupsForChild(String childId) => _perChild('fu:$childId');
  @override
  Stream<List<Referral>> getReferralsForChild(String childId) => _perChild('ref:$childId');
  @override
  Stream<List<Screening>> getScreeningsForChild(String childId) => _perChild('scr:$childId');

  @override
  Stream<List<Followup>> getFollowupsByUser(String uid) => Stream.value(const []);
  @override
  Stream<List<Referral>> getReferralsByUser(String uid) => Stream.value(const []);
  @override
  Stream<List<Screening>> getScreeningsByUser(String uid) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Child _baby(String id, {required String createdBy, String? asha}) => Child(
      childId: id,
      name: 'Baby $id',
      dob: DateTime(2026, 5, 1),
      gender: 'F',
      parentName: 'P',
      parentPhone: '9876543210',
      createdBy: createdBy,
      assignedAsha: asha,
      assignedAshaName: asha == null ? null : 'Sunita',
    );

void main() {
  group('BabyProvider', () {
    test("an ASHA worker's list leaves out the babies the programme gave to another worker", () async {
      final fs = _FakeFs();
      final babies = BabyProvider(firestoreService: fs);
      final loading = babies.listenForUser('asha1', includeAssigned: true);
      await Future<void>.delayed(Duration.zero);
      fs.lists['asha1']!.add((
        children: [
          _baby('own', createdBy: 'asha1'),
          _baby('moved', createdBy: 'asha1', asha: 'asha2'),
          _baby('assigned', createdBy: 'parent1', asha: 'asha1'),
        ],
        fromCache: false,
      ));
      await loading;

      expect(babies.babies.map((c) => c.childId), ['own', 'assigned'],
          reason: 'no alerts or reminders for a baby that is another worker\'s now');
      expect(babies.allBabies.map((c) => c.childId), ['own', 'moved', 'assigned'],
          reason: 'her monthly report still counts the registration');
      expect(babies.childById('moved'), isNotNull, reason: 'older records (screening log) still find the baby');
      await babies.stop();
    });

    test("a parent's baby stays in the list when an ASHA worker is assigned to it", () async {
      final fs = _FakeFs();
      final babies = BabyProvider(firestoreService: fs);
      final loading = babies.listenForUser('parent1');
      await Future<void>.delayed(Duration.zero);
      fs.lists['parent1']!.add((children: [_baby('c1', createdBy: 'parent1', asha: 'asha1')], fromCache: false));
      await loading;
      expect(babies.babies.map((c) => c.childId), ['c1']);
      await babies.stop();
    });

    test("the previous user's slow first load never marks the next user's list as timed out", () async {
      final fs = _FakeFs();
      final babies = BabyProvider(firestoreService: fs);
      // User A: the server never answers (offline); the session ends meanwhile.
      final a = babies.listenForUser('a', timeout: const Duration(milliseconds: 50));
      await Future<void>.delayed(Duration.zero);
      unawaited(babies.stop());
      // User B signs in and their list arrives at once.
      final b = babies.listenForUser('b', timeout: const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      fs.lists['b']!.add((children: [_baby('b1', createdBy: 'b')], fromCache: false));
      await b;
      await a; // A's wait times out now
      expect(babies.loadTimedOut, isFalse);
      expect(babies.isLoaded, isTrue);
      expect(babies.babies.map((c) => c.childId), ['b1']);

      // B's list keeps updating (its subscription was not touched).
      fs.lists['b']!.add((children: [_baby('b1', createdBy: 'b'), _baby('b2', createdBy: 'b')], fromCache: false));
      await Future<void>.delayed(Duration.zero);
      expect(babies.babies.length, 2);
      await babies.stop();
    });
  });

  group('CareProvider per-baby records', () {
    test('screenings are watched only when asked (ASHA monthly report), visits and referrals always', () async {
      final fs = _FakeFs();
      final care = CareProvider(firestoreService: fs);
      care.listenForUser('u1');
      care.watchChildren({'c1'});
      await Future<void>.delayed(Duration.zero);
      expect(fs.listening, {'fu:c1', 'ref:c1'}, reason: 'parents: nothing reads the screenings');
      expect(care.isLoaded, isTrue);

      care.watchChildren({'c1'}, withScreenings: true);
      await Future<void>.delayed(Duration.zero);
      expect(fs.listening, {'fu:c1', 'ref:c1', 'scr:c1'});

      care.watchChildren({'c2'}, withScreenings: true);
      await Future<void>.delayed(Duration.zero);
      expect(fs.listening, {'fu:c2', 'ref:c2', 'scr:c2'}, reason: 'a baby no longer in the set is dropped');

      care.stop();
      await Future<void>.delayed(Duration.zero);
      expect(fs.listening, isEmpty);
    });
  });
}
