import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../data/models/v2/screening.dart';
import '../../../data/services/v2/app_firestore_service.dart';

/// Work data owned by the signed-in user (ASHA worker or parent):
/// follow-up visits, referrals and the screenings they conducted.
/// Reminders are planned from this data by ReminderCoordinator.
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
  List<Followup> _followups = [];
  List<Referral> _referrals = [];
  List<Screening> _screenings = [];
  bool _followupsLoaded = false;
  bool _referralsLoaded = false;

  /// Follow-ups and referrals have arrived at least once (from the server or
  /// the offline cache), so an empty list really means "none".
  bool get isLoaded => _followupsLoaded && _referralsLoaded;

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

  List<Referral> get referrals => List.unmodifiable(_referrals);
  List<Referral> get openReferrals => _referrals.where((r) => r.status != 'resolved').toList();

  /// Screenings conducted by this user, newest first.
  List<Screening> get myScreenings => List.unmodifiable(_screenings);

  int get actionCount =>
      overdue.length + dueToday.length + openReferrals.where((r) => r.isPending).length;

  void listenForUser(String uid) {
    if (_uid == uid && _fuSub != null) return;
    stop(notify: false);
    _uid = uid;
    _fuSub = _fs.getFollowupsByUser(uid).listen((list) {
      _followups = list;
      _followupsLoaded = true;
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('[CareProvider] follow-ups: $e');
      _followupsLoaded = true;
      notifyListeners();
    });
    _refSub = _fs.getReferralsByUser(uid).listen((list) {
      _referrals = list;
      _referralsLoaded = true;
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('[CareProvider] referrals: $e');
      _referralsLoaded = true;
      notifyListeners();
    });
    _scrSub = _fs.getScreeningsByUser(uid).listen((list) {
      _screenings = list;
      notifyListeners();
    }, onError: (Object e) => debugPrint('[CareProvider] screenings: $e'));
  }

  void stop({bool notify = true}) {
    _fuSub?.cancel();
    _refSub?.cancel();
    _scrSub?.cancel();
    _fuSub = null;
    _refSub = null;
    _scrSub = null;
    _uid = null;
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
    await _fs.completeFollowup(followupId, notes: notes, outcome: outcome);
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
    _fuSub?.cancel();
    _refSub?.cancel();
    _scrSub?.cancel();
    super.dispose();
  }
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
