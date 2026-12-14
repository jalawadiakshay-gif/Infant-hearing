import 'dart:async';

import 'package:flutter/material.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/services/v2/app_firestore_service.dart';

/// Children of the signed-in user — a parent's own children, or the infants
/// an ASHA worker registered or was assigned to — plus the "active" child
/// that the questionnaire and BOA test are recorded against.
class BabyProvider extends ChangeNotifier {
  final AppFirestoreService firestoreService;

  BabyProvider({required this.firestoreService});

  /// Every baby the user can read.
  List<Child> _all = [];

  /// The user's work: for an ASHA worker without the babies she registered
  /// that the programme has since given to another worker.
  List<Child> _children = [];
  String? _selectedId;
  bool _isSaving = false;
  bool _loaded = false;
  bool _timedOut = false;
  String? _uid;
  bool _includeAssigned = false;
  StreamSubscription<ChildrenSnapshot>? _sub;
  String? _errorMessage;

  /// The babies to work on (lists, alerts, reminders). For an ASHA worker a
  /// baby she registered but the programme assigned to another worker on the
  /// dashboard is left out: it is that worker's baby now.
  List<Child> get babies => List.unmodifiable(_children);
  List<Child> get children => babies;

  /// Every baby the user can read, also those moved to another worker — for
  /// the monthly report (her registrations still count) and for finding the
  /// baby of an older record ([childById]).
  List<Child> get allBabies => List.unmodifiable(_all);

  void _setChildren(List<Child> all) {
    _all = all;
    final uid = _uid;
    _children = _includeAssigned && uid != null ? [for (final c in all) if (!c.isGivenToAnotherWorker(uid)) c] : all;
  }

  /// The active child (defaults to the most recently registered one).
  Child? get baby {
    if (_children.isEmpty) return null;
    if (_selectedId != null) {
      for (final c in _children) {
        if (c.childId == _selectedId) return c;
      }
    }
    return _children.first;
  }

  bool get isSaving => _isSaving;
  bool get hasBabyData => _children.isNotEmpty;
  bool get hasChildren => _children.isNotEmpty;

  /// True once the server (or a non-empty cache) has answered — until then
  /// "no children" must not be treated as "never registered".
  bool get isLoaded => _loaded;

  /// The server did not answer in time (offline on a fresh install). Screens
  /// stop showing a spinner and let the user act; the router still never
  /// treats this as "no children".
  bool get loadTimedOut => _timedOut;
  String? get errorMessage => _errorMessage;

  Child? childById(String id) {
    for (final c in _all) {
      if (c.childId == id) return c;
    }
    return null;
  }

  void selectBaby(int index) {
    if (index >= 0 && index < _children.length) {
      _selectedId = _children[index].childId;
      notifyListeners();
    }
  }

  void selectChild(String childId) {
    if (_selectedId == childId) return;
    _selectedId = childId;
    notifyListeners();
  }

  /// Starts listening to the user's children ([includeAssigned]: also the
  /// babies assigned to this ASHA worker). Completes on the first
  /// authoritative snapshot or after [timeout] (offline first login).
  Future<void> listenForUser(
    String uid, {
    bool includeAssigned = false,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (_uid == uid && _includeAssigned == includeAssigned && _sub != null) return;
    await stop(notify: false);
    _uid = uid;
    _includeAssigned = includeAssigned;
    _loaded = false;
    _timedOut = false;
    _errorMessage = null;
    final first = Completer<void>();
    final sub = firestoreService.watchChildren(uid, includeAssigned: includeAssigned).listen(
      (snap) {
        _setChildren(snap.children);
        // An empty answer from the local cache is not trustworthy (fresh
        // install, offline) — wait for the server before saying "none".
        if (!snap.fromCache || snap.children.isNotEmpty) _loaded = true;
        if (_loaded && !first.isCompleted) first.complete();
        notifyListeners();
      },
      onError: (Object e) {
        _errorMessage = e.toString();
        if (!first.isCompleted) first.complete();
        notifyListeners();
      },
    );
    _sub = sub;
    try {
      await first.future.timeout(timeout);
    } on TimeoutException {
      // Only if this is still the running list (not stopped or replaced by
      // another user's meanwhile).
      if (!identical(_sub, sub)) return;
      debugPrint('[BabyProvider] children not confirmed yet (offline?)');
      _timedOut = true;
      notifyListeners();
    }
  }

  /// Stops the list. The state is cleared at once, before the subscription
  /// has finished cancelling, so a [listenForUser] started meanwhile (the
  /// next user's session) is never undone by this call.
  Future<void> stop({bool notify = true}) async {
    final cancelling = _sub?.cancel();
    _sub = null;
    _uid = null;
    _includeAssigned = false;
    _all = [];
    _children = [];
    _selectedId = null;
    _loaded = false;
    _timedOut = false;
    if (notify) notifyListeners();
    await cancelling;
  }

  /// Registers a child and makes it the active child. Returns the new id,
  /// or null on failure (see [errorMessage]).
  Future<String?> registerChild({
    required String name,
    required DateTime dob,
    required String gender,
    required String parentName,
    required String parentPhone,
    required String createdBy,
    required bool nicuAdmission,
    String? village,
    String? rchId,
    double? birthWeight,
    int? gestationalAge,
    String? birthType,
    int? nicuDuration,
    String? hospitalName,
    String? pediatricianName,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    final newChild = Child(
      childId: '',
      name: name,
      dob: dob,
      gender: gender,
      parentName: parentName,
      parentPhone: parentPhone,
      village: village,
      rchId: rchId,
      createdBy: createdBy,
      riskNicu: nicuAdmission,
      birthWeight: birthWeight,
      gestationalAge: gestationalAge,
      birthType: birthType,
      nicuDuration: nicuDuration,
      hospitalName: hospitalName,
      pediatricianName: pediatricianName,
      status: 'new',
    );

    try {
      final childId = await firestoreService.registerChild(newChild);
      // Optimistic add so navigation can continue before the stream fires.
      if (childById(childId) == null) {
        _setChildren([newChild.copyWith(childId: childId), ..._all]);
      }
      _selectedId = childId;
      _loaded = true;
      return childId;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Backwards-compatible wrapper used by older screens.
  Future<bool> saveBaby({
    required String name,
    required DateTime dob,
    required String gender,
    required String parentName,
    required String parentPhone,
    required String createdBy,
    required bool nicuAdmission,
    double? birthWeight,
    int? gestationalAge,
    String? birthType,
    int? nicuDuration,
    String? hospitalName,
    String? pediatricianName,
    String? hearingScreeningStatus,
  }) async {
    final id = await registerChild(
      name: name,
      dob: dob,
      gender: gender,
      parentName: parentName,
      parentPhone: parentPhone,
      createdBy: createdBy,
      nicuAdmission: nicuAdmission,
      birthWeight: birthWeight,
      gestationalAge: gestationalAge,
      birthType: birthType,
      nicuDuration: nicuDuration,
      hospitalName: hospitalName,
      pediatricianName: pediatricianName,
    );
    return id != null;
  }

  /// Saves edits to an existing child (no duplicate record is created).
  Future<bool> updateChild(Child updated) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await firestoreService.updateChild(updated);
      _setChildren([
        for (final c in _all) c.childId == updated.childId ? updated : c,
      ]);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> clearBaby() => stop();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
