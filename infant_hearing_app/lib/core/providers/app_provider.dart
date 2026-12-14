import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models/v2/app_user.dart';
import '../../data/services/v2/app_firestore_service.dart';
import '../../features/asha/providers/asha_provider.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/baby/providers/baby_provider.dart';
import '../../features/care/providers/care_provider.dart';
import '../../features/parent/providers/parent_provider.dart';
import '../services/notification_service.dart';

/// Session bootstrap.
///
/// After sign-in (and on every app start) it loads the user's profile,
/// decides the role (parent or ASHA worker) and starts the live data
/// streams. Before this existed nothing loaded the profile or the children,
/// so every app start sent parents back to the profile form and re-saving
/// the baby form created duplicate child records.
class AppProvider extends ChangeNotifier {
  final AuthProvider authProvider;
  final ParentProvider parentProvider;
  final BabyProvider babyProvider;
  final AshaProvider ashaProvider;
  final CareProvider careProvider;
  final AppFirestoreService firestoreService;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  AppUser? _profile;
  AppUser? get profile => _profile;

  bool get isAsha => ashaProvider.isLoggedIn;

  /// The user whose session is loaded (null when nobody is signed in).
  String? _sessionUid;
  String? get sessionUid => _sessionUid;

  Future<void>? _running;

  AppProvider({
    required this.authProvider,
    required this.parentProvider,
    required this.babyProvider,
    required this.ashaProvider,
    required this.careProvider,
    required this.firestoreService,
  }) {
    authProvider.onSignedIn = initializeApp;
    authProvider.addListener(_onAuthChanged);
    babyProvider.addListener(_watchSharedChildren);
  }

  /// Babies whose visits and referrals may also be added by someone else are
  /// watched one by one: all of a parent's babies (an ASHA worker may be
  /// assigned to them), and the babies the programme assigned to an ASHA
  /// worker that someone else registered (the family, or another worker).
  /// A baby an ASHA worker registered but the programme gave to another
  /// worker is not in her list at all (BabyProvider.babies), so that
  /// worker's visits never become her reminders.
  void _watchSharedChildren() {
    final uid = _sessionUid;
    if (uid == null || careProvider.uid != uid) {
      careProvider.watchChildren(const {});
      return;
    }
    final asha = isAsha;
    careProvider.watchChildren(
      {
        for (final c in babyProvider.babies)
          if (!asha || c.isAssignedTo(uid)) c.childId,
      },
      // The ASHA monthly report needs them (first screening of a baby).
      withScreenings: asha,
    );
  }

  /// Signing in (also offline), signing out, or the account being removed
  /// elsewhere: load or clear the session to match.
  void _onAuthChanged() {
    final uid = authProvider.uid;
    if (uid == _sessionUid) return;
    if (uid == null && _running == null) {
      _clearSession();
      notifyListeners();
      return;
    }
    unawaited(initializeApp());
  }

  /// Runs (in the background) once a signed-in session is ready — used to
  /// store PDF reports of earlier screenings that have none yet.
  Future<void> Function(String uid)? onSessionReady;

  /// Loads (or reloads) the session. Safe to call repeatedly.
  Future<void> initializeApp() {
    return _running ??= _initialize().whenComplete(() {
      _running = null;
      // The signed-in user changed while loading: load again for them.
      if (authProvider.uid != _sessionUid) unawaited(initializeApp());
    });
  }

  Future<void> _initialize() async {
    _isInitialized = false;
    notifyListeners();
    try {
      final user = authProvider.isAuthenticated ? authProvider.user : null;
      if (user == null) {
        _clearSession();
        return;
      }
      _sessionUid = user.uid;

      AppUser? profile;
      try {
        profile = await firestoreService.getCurrentUserCachedFirst();
      } catch (e) {
        debugPrint('AppProvider: profile not available ($e)');
      }
      // Signed out while loading: stop (initializeApp starts again).
      if (authProvider.uid != user.uid) return;
      _profile = profile;
      authProvider.setProfile(profile);

      // If the profile could not be read (offline, nothing cached) but this
      // same user just signed in as an ASHA worker, stay in ASHA mode.
      final ashaProfile = (profile?.isAsha ?? false)
          ? profile
          : (profile == null && ashaProvider.asha?.uid == user.uid ? ashaProvider.asha : null);
      if (ashaProfile != null) {
        ashaProvider.attach(ashaProfile);
        parentProvider.setFromProfile(null);
      } else {
        ashaProvider.detach();
        parentProvider.setFromProfile(profile);
      }

      careProvider.listenForUser(user.uid);
      await babyProvider.listenForUser(user.uid, includeAssigned: ashaProfile != null);
      // Signed out (or the account was removed) while the babies loaded:
      // nothing more for this user (initializeApp starts again).
      if (authProvider.uid != user.uid) return;
      _watchSharedChildren();
      final ready = onSessionReady;
      if (ready != null) unawaited(ready(user.uid));
    } catch (e) {
      debugPrint('AppProvider: initialization error: $e');
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  void _clearSession() {
    _sessionUid = null;
    _profile = null;
    ashaProvider.detach();
    parentProvider.clearParent();
    careProvider.stop();
    unawaited(babyProvider.stop());
  }

  /// Stops the session and cancels every reminder, without touching the
  /// sign-in (used when the account was deleted on the server: AuthProvider
  /// has signed it out already, see LocalDataWipe).
  Future<void> endSession() async {
    _clearSession();
    await NotificationService.instance.cancelAll();
    _isInitialized = true;
    notifyListeners();
  }

  /// Signs out of every role and clears the session. The account stays on
  /// the phone, so the same person can sign in again without internet.
  Future<void> signOut() async {
    _clearSession();
    await NotificationService.instance.cancelAll();
    await authProvider.logout();
    _isInitialized = true;
    notifyListeners();
  }

  @override
  void dispose() {
    authProvider.removeListener(_onAuthChanged);
    babyProvider.removeListener(_watchSharedChildren);
    super.dispose();
  }

  /// Full sign-out: also removes the account from this phone. False when it
  /// is not allowed (an account created offline is not set up yet).
  Future<bool> removeAccount() async {
    if (authProvider.deviceAccount?.needsSetup ?? false) {
      return authProvider.removeAccountFromPhone(); // refuses and sets the reason
    }
    _clearSession();
    await NotificationService.instance.cancelAll();
    final removed = await authProvider.removeAccountFromPhone();
    _isInitialized = true;
    notifyListeners();
    return removed;
  }
}
