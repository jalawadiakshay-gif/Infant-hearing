import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';

import '../../../data/models/v2/app_user.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/services/v2/app_firestore_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/services/device_account_store.dart';

enum AshaStatus { idle, loading, success, error }

/// ASHA worker session.
///
/// ASHA accounts are created by the programme administrator in the admin
/// dashboard (ASHA ID + 6-digit PIN). Internally the ID maps to a Firebase
/// e-mail/password account, so every Firestore request is authenticated —
/// the previous hard-coded demo login never signed in to Firebase, which is
/// why the ASHA screens could not load or save any data.
///
/// The worker who used this phone last can sign in again without internet:
/// the PIN is checked on the phone (see [DeviceAccountStore]).
class AshaProvider extends ChangeNotifier {
  final AppFirestoreService _firestoreService;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final AuthProvider? _authProvider;

  AshaProvider({AppFirestoreService? firestoreService, AuthProvider? auth})
      : _firestoreService = firestoreService ?? AppFirestoreService(),
        _authProvider = auth;

  AshaStatus _status = AshaStatus.idle;
  AshaStatus get status => _status;

  /// Localisation key describing the last login error.
  String? _errorKey;
  String? get errorKey => _errorKey;

  AppUser? _asha;
  AppUser? get asha => _asha;

  bool get isLoggedIn => _asha != null;

  /// Internal sign-in e-mail for an ASHA ID (never shown to the user).
  static String emailForAshaId(String ashaId) =>
      '${ashaId.trim().toLowerCase()}@asha.baalshravya.app';

  Future<bool> login({required String ashaId, required String pin}) async {
    _status = AshaStatus.loading;
    _errorKey = null;
    notifyListeners();
    final auth = _authProvider;
    final id = ashaId.trim();
    final code = pin.trim();

    // 1. The worker who used this phone before: the PIN is checked on the
    //    phone, so this works without internet.
    var local = LocalCheck.notSaved;
    if (auth != null) {
      local = await auth.verifySaved(method: SignInMethod.asha, login: id, secret: code);
      if (local == LocalCheck.ok) {
        final profile = await _profileForSavedAccount(auth);
        if (profile == null || !profile.isAsha) {
          _fail('ashaErrNotAsha');
          return false;
        }
        _asha = profile;
        await auth.unlockVerified();
        _status = AshaStatus.success;
        notifyListeners();
        return true;
      }
    }
    if (!await _firestoreService.isOnline()) {
      _fail(switch (local) {
        LocalCheck.wrongSecret => 'ashaErrInvalid',
        LocalCheck.waitBeforeRetry => 'authWaitRetry',
        _ => (auth?.savedLoginWithoutSecret(SignInMethod.asha, id) ?? false) ? 'authNotSavedOffline' : 'authOfflineFirstSignIn',
      });
      return false;
    }
    if (auth?.blocksOtherSignIn(SignInMethod.asha, id) ?? false) {
      _fail('authFinishPendingFirst');
      return false;
    }

    // 2. With internet Firebase checks the ID and PIN.
    await auth?.beginSignIn();
    try {
      await _auth.signInWithEmailAndPassword(
        email: emailForAshaId(id),
        password: code,
      );
      final profile = await _firestoreService.getCurrentUserCachedFirst();
      if (profile == null || !profile.isAsha) {
        await _auth.signOut();
        _fail('ashaErrNotAsha');
        return false;
      }
      _asha = profile;
      await auth?.rememberSignIn(method: SignInMethod.asha, login: id, secret: code, role: 'asha', name: profile.name);
      _status = AshaStatus.success;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'network-request-failed':
          _fail('authOfflineFirstSignIn');
          break;
        case 'too-many-requests':
          _fail('ashaErrTooMany');
          break;
        case 'user-disabled':
          _fail('ashaErrDisabled');
          break;
        default: // user-not-found, wrong-password, invalid-credential, invalid-email
          _fail('ashaErrInvalid');
      }
      return false;
    } on TimeoutException {
      _fail('errNetwork');
      return false;
    } catch (e) {
      debugPrint('[AshaProvider] login failed: $e');
      _fail('ashaErrInvalid');
      return false;
    } finally {
      auth?.endSignIn();
    }
  }

  /// Profile after an offline sign-in: from the phone's copy of the data, or
  /// from what was remembered at the last online sign-in.
  Future<AppUser?> _profileForSavedAccount(AuthProvider auth) async {
    try {
      final p = await _firestoreService.getCurrentUserCachedFirst(timeout: const Duration(seconds: 4));
      if (p != null) return p;
    } catch (_) {
      // Not on the phone and no internet.
    }
    final saved = auth.deviceAccount;
    if (saved == null) return null;
    return AppUser(uid: saved.uid, name: saved.name, phone: '', role: saved.role, ashaId: saved.login);
  }

  void _fail(String key) {
    _errorKey = key;
    _status = AshaStatus.error;
    notifyListeners();
  }

  /// Session bootstrap: the stored profile belongs to an ASHA worker.
  void attach(AppUser profile) {
    _asha = profile;
    _status = AshaStatus.success;
    _errorKey = null;
    notifyListeners();
  }

  void detach() {
    if (_asha == null && _status == AshaStatus.idle) return;
    _asha = null;
    _status = AshaStatus.idle;
    notifyListeners();
  }

  void clearError() {
    _errorKey = null;
    if (_status == AshaStatus.error) _status = AshaStatus.idle;
    notifyListeners();
  }

  /// Registers several infants in one atomic batch (village camp /
  /// anganwadi day). Offline, the batch is saved on the phone and syncs
  /// later — the worker never waits per child.
  Future<int> registerInfants(List<Child> infants) async {
    _status = AshaStatus.loading;
    notifyListeners();
    try {
      final ids = await _firestoreService.registerChildren(infants);
      return ids.length;
    } finally {
      _status = AshaStatus.success;
      notifyListeners();
    }
  }

  /// Changes the signed-in ASHA worker's PIN. Returns null on success or a
  /// localisation key describing the error.
  Future<String?> changePin({required String currentPin, required String newPin}) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) return 'ashaErrInvalid';
    if (!RegExp(r'^\d{6}$').hasMatch(newPin)) return 'pinRequired';
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: currentPin.trim()),
      );
      await user.updatePassword(newPin);
      // Signing in without internet now uses the new PIN.
      await _authProvider?.updateSavedSecret(newPin);
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'network-request-failed':
          return 'errNetwork';
        case 'too-many-requests':
          return 'ashaErrTooMany';
        case 'wrong-password':
        case 'invalid-credential':
        case 'user-mismatch':
          return 'pinWrongCurrent';
        default:
          return 'pinChangeFailed';
      }
    } catch (_) {
      return 'pinChangeFailed';
    }
  }
}
