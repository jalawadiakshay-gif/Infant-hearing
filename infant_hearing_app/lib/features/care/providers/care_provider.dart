import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../data/models/v2/screening.dart';
import '../../../data/services/v2/app_firestore_service.dart';

/// Work data of the signed-in user (ASHA worker or parent): follow-up
/// visits, referrals and the screenings they conducted. Reminders are planned
/// from this data by ReminderCoordinator.
///
/// Besides the user's own records it watches, baby by baby, the babies that
/// someone else can also work on (see [watchChildren]): a parent sees the
/// visits and referrals an ASHA worker adds for their baby, and an ASHA worker
/// sees those of the babies assigned to them. [allFollowups] and [referrals]
/// hold both, each record once.
///
/// Follow-ups are created automatically after a "monitor"/"refer" result
/// (see AppFirestoreService.applyCarePlan) and can also be added by hand.
class CareProvider extends ChangeNotifier {
  final AppFirestoreService _fs;

  CareProvider({required AppFirestoreService firestoreService}) : _fs = firestoreService;

  StreamSubscription<List<Followup>>? _fuSub;
  StreamSubscription<List<Referral>>? _refSub;
  StreamSubscription<List<Screening>>? _scrSub;
  String? _uid;
  List<Followup> _ownFollowups = [];
  List<Referral> _ownReferrals = [];
  List<Screening> _screenings = [];
  bool _followupsLoaded = false;
  bool _referralsLoaded = false;

  // Per-baby records (babies someone else can also work on).
  final Map<String, List<StreamSubscription<Object?>>> _childSubs = {};
  bool _childScreeningsOn = false;
  final Map<String, List<Followup>> _childFollowups = {};
  final Map<String, List<Referral>> _childReferrals = {};
  final Map<String, List<Screening>> _childScreenings = {};

  // Merged lists, rebuilt on every change.
  List<Followup> _followups = [];
  List<Referral> _referrals = [];

  /// Follow-ups and referrals have arrived at least once (from the server or
  /// the offline cache) — the user's own and those of every watched baby — so
  /// an empty list really means "none".
  bool get isLoaded =>
      _followupsLoaded &&
      _referralsLoaded &&
      _childSubs.keys.every((id) => _childFollowups.containsKey(id) && _childReferrals.containsKey(id));

  String? get uid => _uid;

  /// Every follow-up (open and completed), soonest first.
  List<Followup> get allFollowups => List.unmodifiable(_followups);

  /// Open follow-ups, soonest first.
  List<Followup> get openFollowups => _followups.where((f) => !f.completed).toList();
  List<Followup> get completedFollowups => _followups.where((f) => f.completed).toList();
  List<Followup> get overdue => openFollowups.where((f) => f.isOverdue).toList();
  List<Followup> get dueToday => openFollowups.where((f) => f.isDueToday).toList();

  /// Open follow-ups due within the next [days] days (excluding overdue).
  List<Followup> upcoming({int days = 7}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(Duration(days: days + 1));
    return openFollowups.where((f) => !f.isOverdue && f.visitDate.isBefore(limit)).toList();
  }

  /// Every referral (own and of the watched babies), newest first.
  List<Referral> get referrals => List.unmodifiable(_referrals);
  List<Referral> get openReferrals => _referrals.where((r) => r.status != 'resolved').toList();

  /// Screenings conducted by this user, newest first.
  List<Screening> get myScreenings => List.unmodifiable(_screenings);

  /// Screenings of the watched babies by anyone (e.g. the family's own
  /// questionnaire of a baby assigned to this ASHA worker). Empty unless
  /// [watchChildren] was asked to watch screenings (ASHA workers).
  List<Screening> get watchedChildScreenings => [for (final list in _childScreenings.values) ...list];

  int get actionCount =>
      overdue.length + dueToday.length + openReferrals.where((r) => r.isPending).length;

  void listenForUser(String uid) {
    if (_uid == uid && _fuSub != null) return;
    stop(notify: false);
    _uid = uid;
    _fuSub = _fs.getFollowupsByUser(uid).listen((list) {
      _ownFollowups = list;
      _followupsLoaded = true;
      _changed();
    }, onError: (Object e) {
      debugPrint('[CareProvider] follow-ups: $e');
      _followupsLoaded = true;
      _changed();
    });
    _refSub = _fs.getReferralsByUser(uid).listen((list) {
      _ownReferrals = list;
      _referralsLoaded = true;
      _changed();
    }, onError: (Object e) {
      debugPrint('[CareProvider] referrals: $e');
      _referralsLoaded = true;
      _changed();
    });
    _scrSub = _fs.getScreeningsByUser(uid).listen((list) {
      _screenings = list;
      notifyListeners();
    }, onError: (Object e) => debugPrint('[CareProvider] screenings: $e'));
  }

  /// Watches the visits and referrals of [childIds] one by one — the babies
  /// whose records may belong to someone else — and, with [withScreenings],
  /// their screenings too (only the ASHA monthly report needs those; see
  /// [watchedChildScreenings]). Babies no longer in the set are dropped. A
  /// baby that can no longer be read (e.g. assigned to another worker)
  /// simply has no records here.
  void watchChildren(Set<String> childIds, {bool withScreenings = false}) {
    if (_uid == null) childIds = const {};
    var changed = false;
    // Screenings switched on or off: watch every baby again.
    final rewatch = withScreenings != _childScreeningsOn;
    _childScreeningsOn = withScreenings;
    for (final id in _childSubs.keys.toList()) {
      if (!rewatch && childIds.contains(id)) continue;
      for (final sub in _childSubs.remove(id)!) {
        sub.cancel();
      }
      _childFollowups.remove(id);
      _childReferrals.remove(id);
      _childScreenings.remove(id);
      changed = true;
    }
    for (final id in childIds) {
      if (_childSubs.containsKey(id)) continue;
      changed = true;
      _childSubs[id] = [
        _fs.getFollowupsForChild(id).listen((list) {
          _childFollowups[id] = list;
          _changed();
        }, onError: (Object e) {
          debugPrint('[CareProvider] visits of $id: $e');
          _childFollowups[id] = const [];
          _changed();
        }),
        _fs.getReferralsForChild(id).listen((list) {
          _childReferrals[id] = list;
          _changed();
        }, onError: (Object e) {
          debugPrint('[CareProvider] referrals of $id: $e');
          _childReferrals[id] = const [];
          _changed();
        }),
        if (withScreenings)
          _fs.getScreeningsForChild(id).listen((list) {
            _childScreenings[id] = list;
            notifyListeners();
          }, onError: (Object e) {
            debugPrint('[CareProvider] screenings of $id: $e');
            _childScreenings[id] = const [];
            notifyListeners();
          }),
      ];
    }
    if (changed) _changed();
  }

  void _changed() {
    _followups = mergeById(_ownFollowups, _childFollowups.values, (f) => f.followupId)
      ..sort((a, b) => a.visitDate.compareTo(b.visitDate));
    _referrals = mergeById(_ownReferrals, _childReferrals.values, (r) => r.referralId)
      ..sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  void stop({bool notify = true}) {
    _fuSub?.cancel();
    _refSub?.cancel();
    _scrSub?.cancel();
    _fuSub = null;
    _refSub = null;
    _scrSub = null;
    for (final subs in _childSubs.values) {
      for (final sub in subs) {
        sub.cancel();
      }
    }
    _childSubs.clear();
    _childScreeningsOn = false;
    _childFollowups.clear();
    _childReferrals.clear();
    _childScreenings.clear();
    _uid = null;
    _ownFollowups = [];
    _ownReferrals = [];
    _followups = [];
    _referrals = [];
    _screenings = [];
    _followupsLoaded = false;
    _referralsLoaded = false;
    if (notify) notifyListeners();
  }

  // ── Follow-up actions ──────────────────────────────────────────────────────

  Future<void> addFollowup({
    required String childId,
    required DateTime visitDate,
    String purpose = FollowupPurpose.general,
    String? notes,
    String? screeningId,
  }) async {
    final owner = _uid;
    if (owner == null) return;
    await _fs.scheduleFollowup(Followup(
      followupId: '',
      childId: childId,
      ashaId: owner,
      screeningId: screeningId,
      visitDate: DateTime(visitDate.year, visitDate.month, visitDate.day),
      purpose: purpose,
      notes: notes,
    ));
  }

  Future<void> completeFollowup(String followupId, {String? notes, String outcome = VisitOutcome.done}) async {
    await _fs.completeFollowup(followupId, notes: notes, outcome: outcome, completedBy: _uid);
  }

  Future<void> reschedule(String followupId, DateTime date, {String? notes}) =>
      _fs.rescheduleFollowup(followupId, DateTime(date.year, date.month, date.day), notes: notes);

  // ── Referral actions ───────────────────────────────────────────────────────

  Future<void> createReferral({
    required String childId,
    required String reason,
    String hospital = '',
    String? notes,
    String screeningId = '',
  }) async {
    final owner = _uid;
    if (owner == null) return;
    await _fs.createReferral(Referral(
      referralId: '',
      childId: childId,
      ashaId: owner,
      screeningId: screeningId,
      reason: reason,
      hospital: hospital,
      status: 'pending',
      date: DateTime.now(),
      notes: notes,
    ));
  }

  Future<void> updateReferral(
    String referralId, {
    String? status,
    String? hospital,
    String? notes,
    String? outcome,
  }) async {
    if (status != null) {
      await _fs.updateReferralStatus(referralId, status, notes: notes, outcome: outcome);
    }
    final detailNotes = status == null ? notes : null;
    final detailOutcome = status == null ? outcome : null;
    if (hospital != null || detailNotes != null || detailOutcome != null) {
      await _fs.updateReferralDetails(referralId, hospital: hospital, notes: detailNotes, outcome: detailOutcome);
    }
  }

  @override
  void dispose() {
    stop(notify: false);
    super.dispose();
  }
}

/// [own] and every list in [others] as one list, each record once (the copy
/// from [others] wins: it is the per-baby view of the same document).
List<T> mergeById<T>(List<T> own, Iterable<List<T>> others, String Function(T) id) {
  final byId = <String, T>{for (final x in own) id(x): x};
  for (final list in others) {
    for (final x in list) {
      byId[id(x)] = x;
    }
  }
  return byId.values.toList();
}

/// Localisation key for a follow-up purpose.
String followupPurposeKey(String? purpose) => switch (purpose) {
      FollowupPurpose.repeatQuestionnaire => 'purposeRepeatQ',
      FollowupPurpose.boa => 'purposeBoa',
      FollowupPurpose.repeatBoa => 'purposeRepeatBoa',
      FollowupPurpose.audiology => 'purposeAudiology',
      _ => 'purposeGeneral',
    };

/// Localisation key for how a visit ended.
String visitOutcomeKey(String? outcome) => switch (outcome) {
      VisitOutcome.refused => 'outcomeRefused',
      VisitOutcome.moved => 'outcomeMoved',
      _ => 'outcomeDone',
    };

/// Referral workflow states, in order.
const referralStatuses = ['pending', 'scheduled', 'visited', 'tested', 'resolved'];

String referralStatusKey(String status) => switch (status) {
      'scheduled' => 'refStatusScheduled',
      'visited' => 'refStatusVisited',
      'tested' => 'refStatusTested',
      'resolved' => 'refStatusResolved',
      _ => 'refStatusPending',
    };

/// Localisation key for a referral's diagnostic result.
String referralOutcomeKey(String? outcome) => switch (outcome) {
      ReferralOutcome.normal => 'refOutcomeNormal',
      ReferralOutcome.hearingLoss => 'refOutcomeHearingLoss',
      ReferralOutcome.repeat => 'refOutcomeRepeat',
      _ => 'refOutcomeUnknown',
    };
