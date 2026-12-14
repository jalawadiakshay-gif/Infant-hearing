import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/account/account_status.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../data/models/v2/app_user.dart';
import '../../../data/services/v2/app_firestore_service.dart';
import '../services/device_account_store.dart';

enum AuthStatus { idle, loading, success, error }

/// Why an account created without internet could not be set up yet.
enum AccountSetupProblem { emailInUse, invalidEmail, weakPassword }

/// Sign-in, sign-up and sign-out — with and without internet.
///
/// * Signing out keeps the Firebase session on the phone and only locks the
///   app, so the same person can sign in again without internet (password or
///   PIN checked on the phone, see [DeviceAccountStore]).
/// * Online with nobody signed in, a device-only (anonymous) session is
///   started in the background. A parent who registers later without
///   internet gets their account under that session at once; it becomes a
///   normal e-mail account the next time the phone is online, keeping every
///   record made in between.
/// * A new account on this phone, or a different person, still needs
///   internet once (Firebase can only check new credentials online).
/// * With internet, the saved account is checked with the server (at
///   launch, when the app comes back to the front, when the internet
///   returns, after signing in again on the phone). Deleted on the server →
///   signed out and its data removed from the phone ([onAccountDeleted]);
///   turned off or password changed elsewhere → signed out, data kept.
class AuthProvider extends ChangeNotifier with WidgetsBindingObserver {
  /// The project's Google "Web client ID" (Firebase console → Authentication →
  /// Sign-in method → Google; the client_type 3 entry of
  /// android/app/google-services.json). Android needs it to get the ID token
  /// Firebase checks, because this app does not use the google-services Gradle
  /// plugin. Public, not a secret; test/google_sign_in_config_test.dart keeps
  /// it equal to google-services.json.
  static const String googleWebClientId =
      '561253836819-09dq3vnqhdtqaco8u6gmh31mqn9478tv.apps.googleusercontent.com';

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(serverClientId: googleWebClientId);
  final AppFirestoreService firestoreService;
  final DeviceAccountStore _accounts;

  AuthStatus _status = AuthStatus.idle;
  String? _errorMessage;
  String? _errorKey;
  String? _phoneNumber;
  String? _verificationId;
  int? _resendToken;
  AppUser? _currentUserProfile;

  /// A sign-in is running: the new user is not "signed in" for the rest of
  /// the app until it has finished (profile created, account remembered).
  bool _signingIn = false;
  bool _online = true;
  bool _anonymousUnavailable = false;
  Future<void>? _deviceSession;

  /// Password of an account created offline, kept in memory only until the
  /// account is set up online.
  String? _pendingSecret;
  bool _settingUp = false;
  AccountSetupProblem? _setupProblem;
  bool _registeredOffline = false;
  String? _noticeKey;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  AuthProvider({required this.firestoreService, required DeviceAccountStore deviceAccounts})
      : _accounts = deviceAccounts;

  /// Called after a sign-in that happened without a button press — Android
  /// reads the OTP SMS automatically. Set by AppProvider so the session
  /// (profile, children, follow-ups) is loaded in that case too.
  Future<void> Function()? onSignedIn;

  /// Removes what a deleted account left on the phone (records, files,
  /// reminders). Called after it was signed out and forgotten. Set in
  /// main.dart (LocalDataWipe).
  Future<void> Function()? onAccountDeleted;

  /// Last time the server confirmed the saved account (see [checkAccount]).
  DateTime? _lastAccountCheck;
  Future<void>? _accountCheck;

  /// Counts completed sign-ins: an account check that started before one
  /// must not act on the new session (see [_checkAccount]).
  int _signIns = 0;
  bool _wiping = false;
  bool _observing = false;

  AuthStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// Localization key of the last error (newer, translated errors).
  String? get errorKey => _errorKey;

  /// The last error in the user's language.
  String? errorTextIn(AppLocalizations l) => _errorKey != null ? l.tr(_errorKey!) : _errorMessage;

  String? get phoneNumber => _phoneNumber;
  AppUser? get currentUserProfile => _currentUserProfile;
  User? get user => _auth.currentUser;
  bool get isOnline => _online;

  /// The account remembered on this phone, if it belongs to the Firebase session.
  DeviceAccount? get deviceAccount {
    final u = _auth.currentUser;
    final a = _accounts.account;
    return u != null && a != null && a.uid == u.uid ? a : null;
  }

  /// Signed in and not signed out on this phone. The device-only session
  /// (kept for creating an account offline) does not count.
  bool get isAuthenticated {
    final u = _auth.currentUser;
    return sessionCounts(
      signingIn: _signingIn,
      hasUser: u != null,
      anonymous: u?.isAnonymous ?? false,
      account: deviceAccount,
      locked: _accounts.locked,
    );
  }

  /// The rule behind [isAuthenticated]: [account] is the saved account of
  /// the current Firebase user (null if none).
  static bool sessionCounts({
    required bool signingIn,
    required bool hasUser,
    required bool anonymous,
    required DeviceAccount? account,
    required bool locked,
  }) {
    if (signingIn || !hasUser) return false;
    if (account != null && locked) return false; // signed out on this phone
    if (anonymous && !(account?.needsSetup ?? false)) return false; // device-only session
    return true;
  }

  String? get uid => isAuthenticated ? _auth.currentUser?.uid : null;

  /// The account last used on this phone, now signed out: it can sign in
  /// again without internet.
  DeviceAccount? get savedAccount => _accounts.locked ? deviceAccount : null;

  /// The account was created without internet and is not set up online yet.
  bool get needsAccountSetup => isAuthenticated && (deviceAccount?.needsSetup ?? false);
  String? get pendingSetupEmail => needsAccountSetup ? deviceAccount!.login : null;
  AccountSetupProblem? get setupProblem => _setupProblem;
  bool get isSettingUp => _settingUp;

  /// Online, but the password is needed to finish (the app was restarted since).
  bool get setupNeedsPassword => needsAccountSetup && _pendingSecret == null;

  /// The last registration was saved on the phone because there was no internet.
  bool get registeredOffline => _registeredOffline;

  /// Message for the sign-in screens (e.g. the session ended).
  String? get noticeKey => _noticeKey;

  void clearNotice() {
    _noticeKey = null;
    notifyListeners();
  }

  void _setStatus(AuthStatus status, {String? error, String? key}) {
    _status = status;
    _errorMessage = error;
    _errorKey = key;
    notifyListeners();
  }

  void _fail({String? key, String? message}) => _setStatus(AuthStatus.error, error: message, key: key);

  void _failFrom(Object e) {
    if (e is FirebaseAuthException && e.code == 'network-request-failed') {
      _fail(key: 'authOfflineFirstSignIn');
    } else {
      _fail(message: _formatAuthError(e));
    }
  }

  // ── Session, network and the device-only session ──────────────────────────

  /// Starts watching the Firebase session and the network (once, at launch).
  void start() {
    _authSub ??= _auth.authStateChanges().listen((_) => notifyListeners());
    _connSub ??= Connectivity().onConnectivityChanged.listen(_onConnectivity, onError: (_) {});
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    unawaited(_checkOnline().then((_) async {
      await checkAccount(force: true);
      await ensureDeviceSession();
    }));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(checkAccount());
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (online == _online) return;
    _online = online;
    notifyListeners();
    if (online) {
      unawaited(checkAccount());
      unawaited(ensureDeviceSession());
      unawaited(_finishSetupIfPossible());
    }
  }

  Future<bool> _checkOnline() async {
    try {
      final r = await Connectivity().checkConnectivity();
      _online = r.any((c) => c != ConnectivityResult.none);
    } catch (_) {
      _online = true; // unknown: try, and handle the network error
    }
    return _online;
  }

  /// Online with nobody signed in: starts a device-only session, so a new
  /// account can be created later without internet. Needs "Anonymous"
  /// sign-in enabled in the Firebase console; without it, sign-up simply
  /// needs internet.
  Future<void> ensureDeviceSession() {
    return _deviceSession ??= _startDeviceSession().whenComplete(() => _deviceSession = null);
  }

  Future<void> _startDeviceSession() async {
    if (_anonymousUnavailable || _signingIn || _auth.currentUser != null) return;
    if (!await _checkOnline()) return;
    // A sign-in may have started meanwhile (it waits for this future).
    if (_signingIn || _auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'operation-not-allowed' || e.code == 'admin-restricted-operation') _anonymousUnavailable = true;
      debugPrint('[Auth] device session not started: ${e.code}');
    } catch (e) {
      debugPrint('[Auth] device session not started: $e');
    }
  }

  /// Marks a sign-in as running (also used by the ASHA sign-in). Waits for a
  /// device session that is still starting, so it can never replace the
  /// account being signed in.
  Future<void> beginSignIn() async {
    _signingIn = true;
    final starting = _deviceSession;
    if (starting != null) await starting;
  }

  void endSignIn() {
    _signingIn = false;
    notifyListeners();
  }

  // ── The account remembered on this phone ──────────────────────────────────

  /// Remembers the signed-in account after the server accepted it.
  Future<void> rememberSignIn({
    required SignInMethod method,
    required String login,
    String? secret,
    String? role,
    String? name,
  }) async {
    final u = _auth.currentUser;
    if (u == null) return;
    _signIns++;
    await _accounts.remember(
      uid: u.uid,
      role: role ?? _currentUserProfile?.role ?? 'parent',
      name: name ?? _currentUserProfile?.name ?? u.displayName ?? '',
      method: method,
      login: login,
      secret: secret,
    );
    _noticeKey = null;
    _pendingSecret = null;
    _setupProblem = null;
  }

  /// Checks a sign-in against the account saved on this phone (no internet needed).
  Future<LocalCheck> verifySaved({required SignInMethod method, required String login, String? secret}) async {
    final u = _auth.currentUser;
    if (u == null) return LocalCheck.notSaved;
    return _accounts.check(uid: u.uid, method: method, login: login, secret: secret);
  }

  /// Opens the saved account after [verifySaved] said ok.
  Future<void> unlockVerified({String? secret}) async {
    await _accounts.unlock();
    if ((deviceAccount?.needsSetup ?? false) && secret != null) _pendingSecret = secret;
    _noticeKey = null;
    _setStatus(AuthStatus.success);
    unawaited(_afterUnlock());
  }

  /// The saved account has this login but its password was never stored here
  /// (signed in before this version of the app).
  bool savedLoginWithoutSecret(SignInMethod method, String login) {
    final a = deviceAccount;
    return a != null &&
        a.method == method &&
        a.login == DeviceAccountStore.normalize(method, login) &&
        a.usesSecret &&
        !a.hasSecret;
  }

  /// An account created offline is not set up yet: signing in to another
  /// account would lose it.
  bool blocksOtherSignIn(SignInMethod method, String login) {
    final a = deviceAccount;
    return a != null && a.needsSetup && !(a.method == method && a.login == DeviceAccountStore.normalize(method, login));
  }

  /// "Continue as …" for a saved phone or Google account (no password to check).
  Future<bool> continueAsSaved() async {
    final a = savedAccount;
    if (a == null || a.usesSecret) return false;
    await unlockVerified();
    return true;
  }

  /// After the PIN or password was changed with internet.
  Future<void> updateSavedSecret(String secret) async {
    if (deviceAccount?.usesSecret ?? false) await _accounts.changeSecret(secret);
  }

  Future<void> _afterUnlock() async {
    if (!await _checkOnline()) return;
    await checkAccount(force: true);
    await _finishSetupIfPossible();
  }

  // ── Is the saved account still there? ─────────────────────────────────────

  /// With internet, asks the server about the account saved on this phone
  /// (also when it is signed out on the phone). At most every
  /// [accountCheckInterval] unless [force].
  ///
  /// * Deleted (on the admin dashboard, at the person's request): signed
  ///   out, forgotten, and its data removed from the phone.
  /// * Turned off, or the password / PIN changed elsewhere: signed out; the
  ///   records stay and upload after the next sign-in.
  Future<void> checkAccount({bool force = false}) {
    final running = _accountCheck;
    if (running != null) return running;
    if (!force && !accountCheckDue(lastCheck: _lastAccountCheck, now: DateTime.now())) return Future.value();
    return _accountCheck = _checkAccount().whenComplete(() => _accountCheck = null);
  }

  Future<void> _checkAccount() async {
    final account = _accounts.account;
    if (account == null || _signingIn || _wiping) return;
    final signIns = _signIns;
    if (!await _checkOnline()) return;
    final u = _auth.currentUser;
    final ServerAccountState state;
    if (u != null && u.uid == account.uid) {
      state = await _refreshSession(u);
    } else {
      // Firebase already ended the session by itself (it does once the
      // account is deleted, turned off or its password changed): only the
      // dashboard's deletion record tells a deletion apart.
      final deleted = await _deletionRecorded(account.uid);
      state = switch (deleted) {
        true => ServerAccountState.deleted,
        false => ServerAccountState.ended,
        null => ServerAccountState.unknown,
      };
    }
    // A sign-in started or finished meanwhile (also the same person signing in
    // again after the session ended), or the account changed: the answer is
    // about a session that is no longer the current one.
    if (_signingIn || _wiping || _signIns != signIns || _accounts.account?.uid != account.uid) return;
    switch (state) {
      case ServerAccountState.active:
        _lastAccountCheck = DateTime.now();
      case ServerAccountState.deleted:
        await _accountDeleted();
      case ServerAccountState.ended:
        await _endSession('authSessionEnded');
        unawaited(ensureDeviceSession());
      case ServerAccountState.unknown:
        break; // e.g. network trouble: ask again next time
    }
  }

  /// A fresh session token proves the account exists, is on and its
  /// password was not changed elsewhere.
  Future<ServerAccountState> _refreshSession(User u) async {
    try {
      await u.getIdToken(true);
      return ServerAccountState.active;
    } on FirebaseAuthException catch (e) {
      return serverAccountStateFor(e.code);
    } catch (_) {
      return ServerAccountState.unknown;
    }
  }

  /// Null when the server could not be asked.
  Future<bool?> _deletionRecorded(String uid) async {
    try {
      return await firestoreService.isAccountDeleted(uid);
    } catch (e) {
      debugPrint('[Auth] account check later: $e');
      return null;
    }
  }

  /// Deleted on the server: sign out, forget the account, and remove what it
  /// left on the phone. Its unsent changes could never be uploaded any more.
  Future<void> _accountDeleted() async {
    if (_wiping) return;
    _wiping = true;
    try {
      await _endSession('accountDeletedNotice');
      final wipe = onAccountDeleted;
      if (wipe != null) await wipe();
    } catch (e) {
      debugPrint('[Auth] removing the deleted account\'s data failed: $e');
    } finally {
      _wiping = false;
    }
    unawaited(ensureDeviceSession());
  }

  Future<void> _endSession(String noticeKey) async {
    try {
      await _auth.signOut();
    } catch (_) {}
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _accounts.forget();
    _phoneNumber = null;
    _verificationId = null;
    _pendingSecret = null;
    _setupProblem = null;
    _currentUserProfile = null;
    _noticeKey = noticeKey;
    _setStatus(AuthStatus.idle);
  }

  /// A session from before this version has no saved record: create it so
  /// the account can sign in again offline after signing out.
  Future<void> _adopt(User u) async {
    final email = u.email ?? '';
    final providers = u.providerData.map((p) => p.providerId).toSet();
    final method = email.endsWith('@asha.baalshravya.app')
        ? SignInMethod.asha
        : providers.contains('password')
            ? SignInMethod.email
            : providers.contains('google.com')
                ? SignInMethod.google
                : SignInMethod.phone;
    final login = switch (method) {
      SignInMethod.asha => email.split('@').first,
      SignInMethod.phone => u.phoneNumber ?? '',
      _ => email,
    };
    if (login.isEmpty) return;
    await _accounts.remember(
      uid: u.uid,
      role: _currentUserProfile?.role ?? (method == SignInMethod.asha ? 'asha' : 'parent'),
      name: _currentUserProfile?.name ?? u.displayName ?? '',
      method: method,
      login: login,
    );
  }

  // ── Accounts created without internet ─────────────────────────────────────

  Future<void> _finishSetupIfPossible() async {
    final u = _auth.currentUser;
    final a = deviceAccount;
    final secret = _pendingSecret;
    if (u == null || a == null || !a.needsSetup || secret == null || _settingUp) return;
    if (!await _checkOnline()) return;
    _settingUp = true;
    notifyListeners();
    try {
      if (u.isAnonymous) {
        await u.linkWithCredential(EmailAuthProvider.credential(email: a.login, password: secret));
      }
      await _accounts.setupDone();
      _pendingSecret = null;
      _setupProblem = null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
        case 'credential-already-in-use':
          _setupProblem = AccountSetupProblem.emailInUse;
        case 'invalid-email':
          _setupProblem = AccountSetupProblem.invalidEmail;
        case 'weak-password':
          _setupProblem = AccountSetupProblem.weakPassword;
        case 'provider-already-linked':
          await _accounts.setupDone();
          _pendingSecret = null;
        default:
          debugPrint('[Auth] account setup later: ${e.code}'); // e.g. network: try again later
      }
    } catch (e) {
      debugPrint('[Auth] account setup later: $e');
    } finally {
      _settingUp = false;
      notifyListeners();
    }
  }

  /// From the "finish setting up" notice: confirms the password (and maybe
  /// a new e-mail) and sets the account up online.
  Future<bool> finishAccountSetup({required String password, String? email}) async {
    final a = deviceAccount;
    if (a == null || !a.needsSetup) return true;
    final check = await _accounts.check(uid: a.uid, method: a.method, login: a.login, secret: password);
    if (check != LocalCheck.ok) {
      _fail(key: check == LocalCheck.waitBeforeRetry ? 'authWaitRetry' : 'authWrongPassword');
      return false;
    }
    final newEmail = email?.trim();
    if (newEmail != null && newEmail.isNotEmpty && DeviceAccountStore.normalize(a.method, newEmail) != a.login) {
      await _accounts.changeLogin(newEmail);
      final p = _currentUserProfile;
      if (p != null) {
        final updated = p.copyWith(email: newEmail);
        await firestoreService.saveUser(updated);
        _currentUserProfile = updated;
      }
    }
    _pendingSecret = password;
    _setupProblem = null;
    if (!await _checkOnline()) {
      _fail(key: 'errNetwork');
      return false;
    }
    await _finishSetupIfPossible();
    final done = !(deviceAccount?.needsSetup ?? false);
    if (!done && _setupProblem == null) _fail(key: 'authSetupFailed');
    return done;
  }

  // ── Profile ───────────────────────────────────────────────────────────────

  /// Set by the session bootstrap (AppProvider) once the profile is loaded.
  void setProfile(AppUser? profile) {
    _currentUserProfile = profile;
    final u = _auth.currentUser;
    if (u != null && !u.isAnonymous) {
      if (deviceAccount == null) {
        unawaited(_adopt(u));
      } else if (profile != null) {
        unawaited(_accounts.updateName(u.uid, profile.name));
      }
    }
    notifyListeners();
  }

  /// Helper to check if a user who just authenticated in Firebase Auth actually has an account registered in Firestore.
  /// If not found, automatically create an initial parent profile so registration and login are seamless.
  Future<bool> _checkUserRegistered(String identifier) async {
    final user = _auth.currentUser;
    if (user == null) return false;

    _currentUserProfile = await firestoreService.getCurrentUser();
    if (_currentUserProfile == null) {
      // User is NOT registered in Firestore yet! Auto-create initial profile for seamless login/registration.
      final newUser = AppUser(
        uid: user.uid,
        // No made-up name: the parent types their real name on the next
        // screen (the router opens the parent details until they are complete).
        name: user.displayName ?? (user.email != null ? user.email!.split('@').first : ''),
        phone: user.phoneNumber ?? (identifier.contains('@') ? '' : identifier),
        role: 'parent',
        createdAt: DateTime.now(),
      );
      try {
        await firestoreService.saveUser(newUser);
        _currentUserProfile = newUser;
      } catch (e) {
        _setStatus(AuthStatus.error, error: 'Failed to create user profile: ${e.toString()}');
        return false;
      }
    }
    _setStatus(AuthStatus.success);
    return true;
  }

  // ── Phone (OTP) ───────────────────────────────────────────────────────────

  Future<bool> sendOtp(String phone) async {
    _setStatus(AuthStatus.loading);
    // Format phone to Indian format if no + prefix
    final formattedPhone = phone.startsWith('+') ? phone : '+91$phone';
    if (blocksOtherSignIn(SignInMethod.phone, formattedPhone)) {
      _fail(key: 'authFinishPendingFirst');
      return false;
    }
    if (!await _checkOnline()) {
      _fail(key: 'authOfflineFirstSignIn');
      return false;
    }
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        // Re-sending to the same number reuses Firebase's resend token.
        forceResendingToken: formattedPhone == _phoneNumber ? _resendToken : null,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await beginSignIn();
          var ok = false;
          try {
            await _auth.signInWithCredential(credential);
            ok = await _checkUserRegistered(formattedPhone);
            if (ok) await rememberSignIn(method: SignInMethod.phone, login: formattedPhone);
          } catch (e) {
            _failFrom(e);
          } finally {
            endSignIn();
          }
          if (ok) await onSignedIn?.call();
        },
        verificationFailed: (FirebaseAuthException e) {
          _failFrom(e);
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          _resendToken = resendToken;
          _phoneNumber = formattedPhone;
          _setStatus(AuthStatus.success);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
      return true;
    } catch (e) {
      _failFrom(e);
      return false;
    }
  }

  Future<bool> verifyOtp(String otp) async {
    if (_verificationId == null) {
      _setStatus(AuthStatus.error, error: "Verification ID missing. Please send OTP again.");
      return false;
    }

    _setStatus(AuthStatus.loading);
    await beginSignIn();
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );
      await _auth.signInWithCredential(credential);
      final registered = await _checkUserRegistered(_phoneNumber ?? 'Phone');
      if (registered && _phoneNumber != null) {
        await rememberSignIn(method: SignInMethod.phone, login: _phoneNumber!);
      }
      return registered;
    } catch (e) {
      _failFrom(e);
      return false;
    } finally {
      endSignIn();
    }
  }

  // ── E-mail ────────────────────────────────────────────────────────────────

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _setStatus(AuthStatus.loading);

    // 1. The account last used on this phone: the password is checked here,
    //    so this works without internet.
    final local = await verifySaved(method: SignInMethod.email, login: email, secret: password);
    if (local == LocalCheck.ok) {
      await unlockVerified(secret: password);
      return true;
    }
    if (deviceAccount?.needsSetup ?? false) {
      // Created offline: only this phone knows the account until it is set up.
      final same = !blocksOtherSignIn(SignInMethod.email, email);
      _fail(key: local == LocalCheck.waitBeforeRetry ? 'authWaitRetry' : (same ? 'authWrongPassword' : 'authFinishPendingFirst'));
      return false;
    }
    if (!await _checkOnline()) {
      _fail(
        key: switch (local) {
          LocalCheck.wrongSecret => 'authWrongPassword',
          LocalCheck.waitBeforeRetry => 'authWaitRetry',
          _ => savedLoginWithoutSecret(SignInMethod.email, email) ? 'authNotSavedOffline' : 'authOfflineFirstSignIn',
        },
      );
      return false;
    }

    // 2. With internet Firebase checks the password (it may have been changed elsewhere).
    await beginSignIn();
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      final registered = await _checkUserRegistered(email);
      if (registered) await rememberSignIn(method: SignInMethod.email, login: email, secret: password);
      return registered;
    } catch (e) {
      _failFrom(e);
      return false;
    } finally {
      endSignIn();
    }
  }

  /// With internet: creates the account. Without: saves it on this phone
  /// (device session); it becomes a full account the next time it is online.
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
  }) async {
    _setStatus(AuthStatus.loading);
    _registeredOffline = false;
    if (deviceAccount?.needsSetup ?? false) {
      _fail(key: 'authFinishPendingFirst');
      return false;
    }
    await beginSignIn();
    try {
      if (await _checkOnline()) {
        try {
          final current = _auth.currentUser;
          final credential = EmailAuthProvider.credential(email: email.trim(), password: password);
          // The device session becomes the new account (no leftover anonymous user).
          final cred = current != null && current.isAnonymous
              ? await current.linkWithCredential(credential)
              : await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
          await _saveNewParent(cred.user!.uid, fullName, phone, email);
          await rememberSignIn(
            method: SignInMethod.email,
            login: email,
            secret: password,
            role: 'parent',
            name: fullName,
          );
          _setStatus(AuthStatus.success);
          return true;
        } on FirebaseAuthException catch (e) {
          if (e.code != 'network-request-failed') rethrow;
        }
      }
      return await _registerOffline(fullName: fullName, email: email, password: password, phone: phone);
    } catch (e) {
      _fail(message: _formatAuthError(e));
      return false;
    } finally {
      endSignIn();
    }
  }

  Future<bool> _registerOffline({
    required String fullName,
    required String email,
    required String password,
    required String phone,
  }) async {
    final u = _auth.currentUser;
    if (u == null) {
      _fail(key: _anonymousUnavailable ? 'authRegisterNeedsInternet' : 'authOfflineRegisterNeedsSetup');
      return false;
    }
    if (!u.isAnonymous) {
      _fail(key: 'authOfflineRegisterBusy');
      return false;
    }
    await _saveNewParent(u.uid, fullName, phone, email);
    _signIns++;
    await _accounts.remember(
      uid: u.uid,
      role: 'parent',
      name: fullName,
      method: SignInMethod.email,
      login: email,
      secret: password,
      needsSetup: true,
    );
    _pendingSecret = password;
    _registeredOffline = true;
    _setStatus(AuthStatus.success);
    return true;
  }

  Future<void> _saveNewParent(String uid, String name, String phone, String email) async {
    final newUser = AppUser(
      uid: uid,
      name: name,
      phone: phone,
      role: 'parent',
      email: email.trim(),
      createdAt: DateTime.now(),
    );
    await firestoreService.saveUser(newUser);
    _currentUserProfile = newUser;
  }

  // ── Google ────────────────────────────────────────────────────────────────

  Future<bool> registerWithGoogle({required String phone}) async {
    _setStatus(AuthStatus.loading);
    if (!await _googleAllowed()) return false;
    await beginSignIn();
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        _setStatus(AuthStatus.idle);
        return false;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final cred = await _auth.signInWithCredential(credential);
      // If this Google account already has a profile (e.g. an ASHA worker),
      // keep it — saving a fresh 'parent' profile with merge would silently
      // overwrite their role.
      final existing = await firestoreService.getCurrentUser();
      if (existing != null) {
        _currentUserProfile = existing;
      } else if (cred.user != null) {
        final newUser = AppUser(
          uid: cred.user!.uid,
          name: googleUser.displayName ?? googleUser.email.split('@').first,
          phone: phone,
          role: 'parent',
          createdAt: DateTime.now(),
        );
        await firestoreService.saveUser(newUser);
        _currentUserProfile = newUser;
      }
      await rememberSignIn(method: SignInMethod.google, login: googleUser.email);
      _setStatus(AuthStatus.success);
      return true;
    } catch (e) {
      _failFrom(e);
      return false;
    } finally {
      endSignIn();
    }
  }

  // Google sign in wrapper
  Future<bool> signInWithGoogle() async {
    _setStatus(AuthStatus.loading);
    if (!await _googleAllowed()) return false;
    await beginSignIn();
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        _setStatus(AuthStatus.idle);
        return false;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await _auth.signInWithCredential(credential);
      final registered = await _checkUserRegistered(googleUser.email);
      if (registered) await rememberSignIn(method: SignInMethod.google, login: googleUser.email);
      return registered;
    } catch (e) {
      _failFrom(e);
      return false;
    } finally {
      endSignIn();
    }
  }

  /// Lets the user choose a Google account (the chooser is always shown) and
  /// returns its Firebase credential, or null when they cancel.
  Future<AuthCredential?> pickGoogleCredential() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    final account = await _googleSignIn.signIn();
    if (account == null) return null;
    final a = await account.authentication;
    return GoogleAuthProvider.credential(accessToken: a.accessToken, idToken: a.idToken);
  }

  /// The Google account linked to the signed-in account, if any.
  String? get linkedGoogleEmail {
    for (final p in _auth.currentUser?.providerData ?? const <UserInfo>[]) {
      if (p.providerId == 'google.com') return p.email ?? '';
    }
    return null;
  }

  /// Links a Google account to the signed-in account, so an ASHA worker can
  /// next time sign in with Google instead of the ASHA ID and PIN (same
  /// account, same records). Returns null when linked, '' when the user
  /// cancelled, otherwise a translation key.
  Future<String?> linkGoogleAccount() async {
    final u = _auth.currentUser;
    if (u == null) return 'googleLinkFailed';
    if (!await _checkOnline()) return 'googleLinkOffline';
    try {
      final credential = await pickGoogleCredential();
      if (credential == null) return '';
      await u.linkWithCredential(credential);
      await u.reload();
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'provider-already-linked':
          return null;
        case 'credential-already-in-use':
        case 'email-already-in-use':
        case 'account-exists-with-different-credential':
          return 'googleLinkInUse';
        case 'network-request-failed':
          return 'googleLinkOffline';
        default:
          debugPrint('[Auth] link Google failed: ${e.code}');
          return 'googleLinkFailed';
      }
    } catch (e) {
      debugPrint('[Auth] link Google failed: $e');
      return 'googleLinkFailed';
    }
  }

  /// Signs the Google session out (not the Firebase session).
  Future<void> signOutGoogleOnly() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }

  /// Google sign-in needs internet and must not replace an account created offline.
  Future<bool> _googleAllowed() async {
    if (deviceAccount?.needsSetup ?? false) {
      _fail(key: 'authFinishPendingFirst');
      return false;
    }
    if (!await _checkOnline()) {
      _fail(key: 'authOfflineFirstSignIn');
      return false;
    }
    return true;
  }

  // ── Password reset and sign-out ───────────────────────────────────────────

  /// Sends a password-reset e-mail (e-mail/password accounts only).
  Future<bool> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return true;
    } catch (e) {
      _errorMessage = _formatAuthError(e);
      _errorKey = null;
      notifyListeners();
      return false;
    }
  }

  /// Signs out but keeps the account on this phone, so the same person can
  /// sign in again without internet. Records not yet uploaded keep syncing.
  Future<void> logout() async {
    final u = _auth.currentUser;
    if (u != null) {
      if (deviceAccount == null && !u.isAnonymous) await _adopt(u);
      await _accounts.lock();
    }
    _phoneNumber = null;
    _verificationId = null;
    _currentUserProfile = null;
    _pendingSecret = null;
    _setStatus(AuthStatus.idle);
  }

  /// Full sign-out: removes the account from this phone (signing in again
  /// needs internet). Not allowed while an account created offline is still
  /// waiting to be set up — its records would be lost.
  Future<bool> removeAccountFromPhone() async {
    if (deviceAccount?.needsSetup ?? false) {
      _fail(key: 'authFinishPendingFirst');
      return false;
    }
    try {
      await _auth.signOut();
    } catch (_) {}
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _accounts.forget();
    _phoneNumber = null;
    _verificationId = null;
    _currentUserProfile = null;
    _pendingSecret = null;
    _setupProblem = null;
    _setStatus(AuthStatus.idle);
    unawaited(ensureDeviceSession());
    return true;
  }

  void reset() {
    _status = AuthStatus.idle;
    _errorMessage = null;
    _errorKey = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _connSub?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _formatAuthError(Object e) {
    final str = e.toString();
    if (str.contains('10:') || str.contains('sign_in_failed') || str.contains('12500') || str.contains('DEVELOPER_ERROR')) {
      return 'Google Sign-In failed (Error 10: Please add your debug/release APK SHA-1 fingerprint in the Firebase Console under Project Settings -> Android).';
    }
    if (str.contains('invalid-credential') || str.contains('user-not-found') || str.contains('wrong-password')) {
      return 'Invalid email or password. If you registered with Google, please click "Sign In with Google".';
    }
    if (str.contains('email-already-in-use') || str.contains('credential-already-in-use')) {
      return 'This email address is already registered. Please sign in instead.';
    }
    if (str.contains('network-request-failed')) {
      return 'Network connection error. Please check your internet connection.';
    }
    if (str.contains('invalid-verification-code') || str.contains('session-expired')) {
      return 'Invalid or expired OTP verification code. Please request a new code.';
    }
    return str.replaceAll('Exception: ', '').replaceAll('PlatformException(', '').replaceAll('[]', '').trim();
  }
}
