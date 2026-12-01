import 'dart:async';

import 'package:flutter/material.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/services/v2/app_firestore_service.dart';

/// Children registered by the signed-in user (a parent's own children, or
/// the infants an ASHA worker registered) plus the "active" child that the
/// questionnaire and BOA test are recorded against.
class BabyProvider extends ChangeNotifier {
  final AppFirestoreService firestoreService;

  BabyProvider({required this.firestoreService});

  List<Child> _children = [];
  String? _selectedId;
  bool _isSaving = false;
  bool _loaded = false;
  bool _timedOut = false;
  String? _uid;
  StreamSubscription<({List<Child> children, bool fromCache})>? _sub;
  String? _errorMessage;

  List<Child> get babies => List.unmodifiable(_children);
  List<Child> get children => babies;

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
    for (final c in _children) {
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

  /// Starts listening to the user's children. Completes on the first
  /// authoritative snapshot or after [timeout] (offline first login).
  Future<void> listenForUser(String uid, {Duration timeout = const Duration(seconds: 8)}) async {
    if (_uid == uid && _sub != null) return;
    await stop(notify: false);
    _uid = uid;
    _loaded = false;
    _timedOut = false;
    _errorMessage = null;
    final first = Completer<void>();
    _sub = firestoreService.watchChildren(uid).listen(
      (snap) {
        _children = snap.children;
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
    try {
      await first.future.timeout(timeout);
    } on TimeoutException {
      debugPrint('[BabyProvider] children not confirmed yet (offline?)');
      _timedOut = true;
      notifyListeners();
    }
  }

  Future<void> stop({bool notify = true}) async {
    await _sub?.cancel();
    _sub = null;
    _uid = null;
    _children = [];
    _selectedId = null;
    _loaded = false;
    _timedOut = false;
    if (notify) notifyListeners();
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
        _children = [newChild.copyWith(childId: childId), ..._children];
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
      _children = [
        for (final c in _children) c.childId == updated.childId ? updated : c,
      ];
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
