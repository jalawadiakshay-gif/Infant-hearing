import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How an account signs in when there is internet.
enum SignInMethod { email, asha, phone, google }

/// The account last used on this phone. Its owner can sign in again without
/// internet: the Firebase session stays on the phone and the password or
/// ASHA PIN is checked against a salted, stretched hash (never stored as is).
class DeviceAccount {
  const DeviceAccount({
    required this.uid,
    required this.role,
    required this.name,
    required this.method,
    required this.login,
    this.salt,
    this.hash,
    this.iterations = DeviceAccountStore.iterations,
    this.needsSetup = false,
  });

  final String uid;
  final String role;
  final String name;
  final SignInMethod method;

  /// E-mail, ASHA ID or phone number, in the form [DeviceAccountStore.normalize] gives.
  final String login;
  final String? salt;
  final String? hash;
  final int iterations;

  /// Created without internet; becomes a full account the next time the phone is online.
  final bool needsSetup;

  /// Signs in with a password or PIN (e-mail and ASHA accounts).
  bool get usesSecret => method == SignInMethod.email || method == SignInMethod.asha;
  bool get hasSecret => salt != null && hash != null;

  DeviceAccount copyWith({String? name, String? login, String? salt, String? hash, int? iterations, bool? needsSetup}) =>
      DeviceAccount(
        uid: uid,
        role: role,
        name: name ?? this.name,
        method: method,
        login: login ?? this.login,
        salt: salt ?? this.salt,
        hash: hash ?? this.hash,
        iterations: iterations ?? this.iterations,
        needsSetup: needsSetup ?? this.needsSetup,
      );

  Map<String, Object?> toJson() => {
        'uid': uid,
        'role': role,
        'name': name,
        'method': method.name,
        'login': login,
        'salt': salt,
        'hash': hash,
        'iterations': iterations,
        'needsSetup': needsSetup,
      };

  static DeviceAccount? fromJson(Object? json) {
    if (json is! Map) return null;
    final method = SignInMethod.values.where((m) => m.name == json['method']).firstOrNull;
    final uid = json['uid'], login = json['login'];
    if (method == null || uid is! String || login is! String) return null;
    return DeviceAccount(
      uid: uid,
      role: json['role'] as String? ?? 'parent',
      name: json['name'] as String? ?? '',
      method: method,
      login: login,
      salt: json['salt'] as String?,
      hash: json['hash'] as String?,
      iterations: json['iterations'] as int? ?? DeviceAccountStore.iterations,
      needsSetup: json['needsSetup'] as bool? ?? false,
    );
  }
}

/// Result of checking a sign-in on the phone.
enum LocalCheck {
  ok,

  /// Same account, wrong password or PIN.
  wrongSecret,

  /// Not the account saved on this phone (or its password was never saved here).
  notSaved,

  /// Too many wrong tries: wait a few minutes (or sign in with internet).
  waitBeforeRetry,
}

/// Remembers the account last used on this phone and whether it is signed
/// out ("locked"). Kept in the app's private storage.
class DeviceAccountStore {
  DeviceAccountStore(this._prefs) {
    _load();
  }

  static Future<DeviceAccountStore> open() async => DeviceAccountStore(await SharedPreferences.getInstance());

  static const _key = 'device_account_v1';

  /// PBKDF2 rounds: slow enough to make guessing expensive, fast enough on a
  /// low-cost phone (runs off the UI thread).
  static const iterations = 10000;

  /// Wrong tries allowed before a pause (5, 10, 15… minutes).
  static const freeTries = 5;

  final SharedPreferences _prefs;
  DeviceAccount? _account;
  bool _locked = false;
  int _failures = 0;
  DateTime? _retryAt;

  DeviceAccount? get account => _account;

  /// Signed out, but the account stays on the phone so it can sign in again offline.
  bool get locked => _account != null && _locked;
  DateTime? get retryAt => _retryAt;

  static String normalize(SignInMethod method, String login) => switch (method) {
        SignInMethod.email || SignInMethod.google => login.trim().toLowerCase(),
        SignInMethod.asha => login.trim().toUpperCase(),
        SignInMethod.phone => login.replaceAll(RegExp(r'[^\d+]'), ''),
      };

  /// Saves the account after a sign-in the server accepted (or an offline
  /// registration). [secret] is the password or PIN, stored only as a hash.
  Future<void> remember({
    required String uid,
    required String role,
    required String name,
    required SignInMethod method,
    required String login,
    String? secret,
    bool needsSetup = false,
  }) async {
    final normalized = normalize(method, login);
    final old = _account;
    var salt = old?.uid == uid && old?.method == method && old?.login == normalized ? old?.salt : null;
    var hash = salt == null ? null : old?.hash;
    if (secret != null) {
      final s = _newSalt();
      salt = base64Encode(s);
      hash = base64Encode(await hashSecret(secret, s, iterations));
    }
    _account = DeviceAccount(
      uid: uid,
      role: role,
      name: name,
      method: method,
      login: normalized,
      salt: salt,
      hash: hash,
      needsSetup: needsSetup,
    );
    _locked = false;
    _failures = 0;
    _retryAt = null;
    await _save();
  }

  /// Checks a sign-in against the saved account — no internet needed.
  Future<LocalCheck> check({
    required String uid,
    required SignInMethod method,
    required String login,
    String? secret,
    DateTime? now,
  }) async {
    final a = _account;
    if (a == null || a.uid != uid || a.method != method || a.login != normalize(method, login)) {
      return LocalCheck.notSaved;
    }
    if (a.usesSecret) {
      if (!a.hasSecret) return LocalCheck.notSaved;
      final time = now ?? DateTime.now();
      final retryAt = _retryAt;
      if (retryAt != null && time.isBefore(retryAt)) return LocalCheck.waitBeforeRetry;
      final given = await hashSecret(secret ?? '', base64Decode(a.salt!), a.iterations);
      if (!_sameBytes(given, base64Decode(a.hash!))) {
        _failures++;
        if (_failures % freeTries == 0) _retryAt = time.add(Duration(minutes: 5 * (_failures ~/ freeTries)));
        await _save();
        return LocalCheck.wrongSecret;
      }
    }
    if (_failures != 0 || _retryAt != null) {
      _failures = 0;
      _retryAt = null;
      await _save();
    }
    return LocalCheck.ok;
  }

  Future<void> lock() async {
    if (_account == null) return;
    _locked = true;
    await _save();
  }

  Future<void> unlock() async {
    _locked = false;
    await _save();
  }

  /// Removes the account from the phone (full sign-out).
  Future<void> forget() async {
    _account = null;
    _locked = false;
    _failures = 0;
    _retryAt = null;
    await _prefs.remove(_key);
  }

  /// The offline-created account is now a full account (maybe with another e-mail).
  Future<void> setupDone({String? login}) async {
    final a = _account;
    if (a == null) return;
    _account = a.copyWith(needsSetup: false, login: login == null ? null : normalize(a.method, login));
    await _save();
  }

  Future<void> changeLogin(String login) async {
    final a = _account;
    if (a == null) return;
    _account = a.copyWith(login: normalize(a.method, login));
    await _save();
  }

  /// New password or PIN (after it was changed with internet).
  Future<void> changeSecret(String secret) async {
    final a = _account;
    if (a == null) return;
    final s = _newSalt();
    _account = a.copyWith(salt: base64Encode(s), hash: base64Encode(await hashSecret(secret, s, iterations)));
    await _save();
  }

  Future<void> updateName(String uid, String name) async {
    final a = _account;
    if (a == null || a.uid != uid || a.name == name || name.isEmpty) return;
    _account = a.copyWith(name: name);
    await _save();
  }

  void _load() {
    try {
      final raw = _prefs.getString(_key);
      if (raw == null) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _account = DeviceAccount.fromJson(json['account']);
      _locked = json['locked'] as bool? ?? false;
      _failures = json['failures'] as int? ?? 0;
      final retry = json['retryAt'] as String?;
      _retryAt = retry == null ? null : DateTime.tryParse(retry);
    } catch (_) {
      _account = null; // unreadable: behave as a new phone
    }
  }

  Future<void> _save() => _prefs.setString(
        _key,
        jsonEncode({
          'account': _account?.toJson(),
          'locked': _locked,
          'failures': _failures,
          'retryAt': _retryAt?.toIso8601String(),
        }),
      );

  static Uint8List _newSalt() {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(16, (_) => r.nextInt(256)));
  }

  /// PBKDF2-HMAC-SHA256 of [secret], off the UI thread.
  static Future<Uint8List> hashSecret(String secret, List<int> salt, int rounds) {
    final password = utf8.encode(secret);
    final saltCopy = List<int>.of(salt);
    return Isolate.run(() => pbkdf2(password, saltCopy, rounds, 32));
  }

  /// PBKDF2 with HMAC-SHA256 (RFC 8018).
  static Uint8List pbkdf2(List<int> password, List<int> salt, int rounds, int length) {
    final hmac = Hmac(sha256, password);
    final out = BytesBuilder(copy: false);
    for (var block = 1; out.length < length; block++) {
      final first = Uint8List(salt.length + 4)..setAll(0, salt);
      ByteData.sublistView(first).setUint32(salt.length, block);
      var u = hmac.convert(first).bytes;
      final t = Uint8List.fromList(u);
      for (var i = 1; i < rounds; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }
    return Uint8List.sublistView(out.toBytes(), 0, length);
  }

  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
