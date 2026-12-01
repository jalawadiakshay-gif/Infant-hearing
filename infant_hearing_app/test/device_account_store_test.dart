import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/features/auth/services/device_account_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

void main() {
  late DeviceAccountStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await DeviceAccountStore.open();
  });

  group('PBKDF2-HMAC-SHA256 (values from Python hashlib)', () {
    test('known answers', () {
      final p = utf8.encode('password'), s = utf8.encode('salt');
      expect(hex(DeviceAccountStore.pbkdf2(p, s, 1, 32)),
          '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
      expect(hex(DeviceAccountStore.pbkdf2(p, s, 2, 32)),
          'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
      expect(hex(DeviceAccountStore.pbkdf2(p, s, 4096, 32)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
    });

    test('the rounds used by the app, off the UI thread', () async {
      final h = await DeviceAccountStore.hashSecret('123456', List.generate(16, (i) => i), DeviceAccountStore.iterations);
      expect(hex(h), 'a9660861d611d46a191971eccf0cc895ee7cd58091c1973ee6d60a5c4f304219');
    });
  });

  group('signing in again on this phone', () {
    Future<void> rememberAsha() => store.remember(
          uid: 'u1',
          role: 'asha',
          name: 'Sunita',
          method: SignInMethod.asha,
          login: 'asha001',
          secret: '123456',
        );

    test('the right PIN works; the PIN itself is never stored', () async {
      await rememberAsha();
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'ASHA001', secret: '123456'), LocalCheck.ok);
      final saved = (await SharedPreferences.getInstance()).getString('device_account_v1')!;
      expect(saved, isNot(contains('123456')));
    });

    test('a wrong PIN, another ID or another user is refused', () async {
      await rememberAsha();
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha001', secret: '654321'),
          LocalCheck.wrongSecret);
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha002', secret: '123456'),
          LocalCheck.notSaved);
      expect(await store.check(uid: 'u2', method: SignInMethod.asha, login: 'asha001', secret: '123456'),
          LocalCheck.notSaved);
      expect(await store.check(uid: 'u1', method: SignInMethod.email, login: 'asha001', secret: '123456'),
          LocalCheck.notSaved);
    });

    test('e-mail is matched without case or spaces', () async {
      await store.remember(
          uid: 'u1', role: 'parent', name: 'Asha', method: SignInMethod.email, login: ' Mother@Mail.com ', secret: 'secret12');
      expect(await store.check(uid: 'u1', method: SignInMethod.email, login: 'mother@mail.com', secret: 'secret12'),
          LocalCheck.ok);
    });

    test('after 5 wrong tries there is a pause, then it works again', () async {
      await rememberAsha();
      final t0 = DateTime(2026, 11, 22, 10);
      for (var i = 0; i < DeviceAccountStore.freeTries; i++) {
        expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha001', secret: '000000', now: t0),
            LocalCheck.wrongSecret);
      }
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha001', secret: '123456', now: t0),
          LocalCheck.waitBeforeRetry);
      final later = t0.add(const Duration(minutes: 6));
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha001', secret: '123456', now: later),
          LocalCheck.ok);
    });

    test('phone and Google accounts need no secret; password accounts without a saved hash do', () async {
      await store.remember(uid: 'u1', role: 'parent', name: 'Ravi', method: SignInMethod.phone, login: '+91 98450 12345');
      expect(await store.check(uid: 'u1', method: SignInMethod.phone, login: '+919845012345'), LocalCheck.ok);
      await store.remember(uid: 'u2', role: 'parent', name: 'Ravi', method: SignInMethod.email, login: 'r@x.in');
      expect(await store.check(uid: 'u2', method: SignInMethod.email, login: 'r@x.in', secret: 'anything'),
          LocalCheck.notSaved);
    });

    test('signing out locks; the lock and account survive an app restart', () async {
      await rememberAsha();
      await store.lock();
      final reopened = await DeviceAccountStore.open();
      expect(reopened.locked, isTrue);
      expect(reopened.account!.name, 'Sunita');
      await reopened.unlock();
      expect((await DeviceAccountStore.open()).locked, isFalse);
    });

    test('removing the account forgets everything', () async {
      await rememberAsha();
      await store.forget();
      expect(store.account, isNull);
      expect((await DeviceAccountStore.open()).account, isNull);
    });

    test('a new PIN replaces the old one', () async {
      await rememberAsha();
      await store.changeSecret('222222');
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha001', secret: '123456'),
          LocalCheck.wrongSecret);
      expect(await store.check(uid: 'u1', method: SignInMethod.asha, login: 'asha001', secret: '222222'), LocalCheck.ok);
    });

    test('an account created offline is set up later, maybe with another e-mail', () async {
      await store.remember(
          uid: 'anon1', role: 'parent', name: 'Meena', method: SignInMethod.email, login: 'm@x.in', secret: 'secret12',
          needsSetup: true);
      expect(store.account!.needsSetup, isTrue);
      await store.setupDone(login: 'Meena@X.in');
      expect(store.account!.needsSetup, isFalse);
      expect(await store.check(uid: 'anon1', method: SignInMethod.email, login: 'meena@x.in', secret: 'secret12'),
          LocalCheck.ok);
    });

    test('an unreadable saved value behaves like a new phone', () async {
      SharedPreferences.setMockInitialValues({'device_account_v1': '{not json'});
      final s = await DeviceAccountStore.open();
      expect(s.account, isNull);
      expect(s.locked, isFalse);
    });
  });
}
