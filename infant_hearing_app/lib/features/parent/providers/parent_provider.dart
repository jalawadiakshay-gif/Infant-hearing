import 'package:flutter/material.dart';
import '../../../data/models/v2/app_user.dart';
import '../../../data/services/v2/app_firestore_service.dart';

/// The signed-in parent / guardian profile.
class ParentProvider extends ChangeNotifier {
  final AppFirestoreService firestoreService;

  /// Complete profile (guardian form saved) — gates onboarding.
  AppUser? _parent;

  /// Whatever profile exists (may be the minimal auto-created one); used to
  /// pre-fill the guardian form.
  AppUser? _draft;
  bool _isSaving = false;
  bool _hasDeclared = false;

  ParentProvider({required this.firestoreService});

  AppUser? get parent => _parent;
  AppUser? get draft => _parent ?? _draft;
  bool get isSaving => _isSaving;
  bool get hasParentData => _parent != null;
  bool get hasDeclared => _hasDeclared;

  void setDeclaration(bool value) {
    _hasDeclared = value;
    notifyListeners();
  }

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// Called by the session bootstrap with the stored profile.
  void setFromProfile(AppUser? profile) {
    _draft = profile;
    _parent = (profile != null && profile.isProfileComplete) ? profile : null;
    _hasDeclared = _parent != null;
    notifyListeners();
  }

  Future<void> fetchParent() async {
    _errorMessage = null;
    try {
      setFromProfile(await firestoreService.getCurrentUser());
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<bool> saveParent(AppUser parent) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await firestoreService.saveUser(parent);
      _parent = parent;
      _draft = parent;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Asks the programme team to delete this account and the babies' records
  /// ([request] true), or withdraws the request. Saved offline too (it syncs
  /// later). Returns false if it could not be saved.
  Future<bool> setDeletionRequest(bool request) async {
    final user = draft;
    if (user == null) return false;
    final at = request ? DateTime.now() : null;
    _errorMessage = null;
    try {
      await firestoreService.setDeletionRequest(user.uid, at);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
    final updated = user.withDeletionRequest(at);
    if (_parent != null) _parent = updated;
    _draft = updated;
    notifyListeners();
    return true;
  }

  Future<void> clearParent() async {
    _parent = null;
    _draft = null;
    _hasDeclared = false;
    notifyListeners();
  }
}
