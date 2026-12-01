import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/features/auth/services/device_account_store.dart';

void main() {
  group('who counts as signed in', () {
    const parent = DeviceAccount(uid: 'u1', role: 'parent', name: 'Meena', method: SignInMethod.email, login: 'm@x.in');
    const offline = DeviceAccount(
        uid: 'a1', role: 'parent', name: 'Meena', method: SignInMethod.email, login: 'm@x.in', needsSetup: true);

    bool counts({
      bool signingIn = false,
      bool hasUser = true,
      bool anonymous = false,
      DeviceAccount? account,
      bool locked = false,
    }) =>
        AuthProvider.sessionCounts(
            signingIn: signingIn, hasUser: hasUser, anonymous: anonymous, account: account, locked: locked);

    test('a normal session (also one from before this version, with no saved record)', () {
      expect(counts(account: parent), isTrue);
      expect(counts(account: null), isTrue);
    });

    test('nobody signed in', () => expect(counts(hasUser: false), isFalse));

    test('signed out on this phone: locked until signing in again (offline too)', () {
      expect(counts(account: parent, locked: true), isFalse);
    });

    test('the background device session alone is not a signed-in user', () {
      expect(counts(anonymous: true), isFalse);
    });

    test('an account created offline counts, until it is signed out', () {
      expect(counts(anonymous: true, account: offline), isTrue);
      expect(counts(anonymous: true, account: offline, locked: true), isFalse);
    });

    test('not while a sign-in is still running', () {
      expect(counts(signingIn: true, account: parent), isFalse);
    });
  });

  test('every sign-in message exists in all four languages', () {
    final keys = <String>{};
    final pattern = RegExp(r"""'((?:auth|asha)[A-Z][A-Za-z]+|errNetwork)'""");
    for (final path in [
      'lib/features/auth/providers/auth_provider.dart',
      'lib/features/asha/providers/asha_provider.dart',
      'lib/features/auth/widgets/account_setup_banner.dart',
      'lib/features/auth/screens/role_selection_screen.dart',
    ]) {
      keys.addAll(pattern.allMatches(File(path).readAsStringSync()).map((m) => m.group(1)!));
    }
    expect(keys, contains('authOfflineFirstSignIn'));
    for (final lang in ['en', 'hi', 'kn', 'mr']) {
      final arb = json.decode(File('lib/core/localization/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;
      final missing = keys.where((k) => (arb[k] as String?)?.trim().isNotEmpty != true).toList();
      expect(missing, isEmpty, reason: 'missing in $lang');
    }
  });
}
