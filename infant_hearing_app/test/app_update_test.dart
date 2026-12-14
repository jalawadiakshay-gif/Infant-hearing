import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/update/app_update.dart';

/// "Please update" prompt: what the installed build shows for the settings
/// the programme team saved on the dashboard.
void main() {
  group('Reading the settings', () {
    test('a full document', () {
      final info = AppUpdateInfo.fromMap({
        'latestBuild': 5,
        'latestVersion': ' 1.0.4 ',
        'minBuild': 3,
        'downloadUrl': 'https://appdistribution.firebase.google.com/testerapps',
        'message': 'Fixes the BOA test.',
      });
      expect(info.latestBuild, 5);
      expect(info.latestVersion, '1.0.4');
      expect(info.minBuild, 3);
      expect(info.downloadUrl, startsWith('https://'));
      expect(info.message, 'Fixes the BOA test.');
    });

    test('nothing saved yet, or broken values: never a prompt', () {
      for (final data in <Map<String, dynamic>?>[
        null,
        {},
        {'latestBuild': 'five', 'minBuild': -2},
        {'latestBuild': 4.5, 'minBuild': double.nan},
        {'latestBuild': 0},
      ]) {
        final info = AppUpdateInfo.fromMap(data);
        expect(info.urgencyFor(1), UpdateUrgency.none, reason: '$data');
      }
    });

    test('only https download links are kept', () {
      expect(AppUpdateInfo.fromMap({'downloadUrl': 'http://example.org'}).downloadUrl, isNull);
      expect(AppUpdateInfo.fromMap({'downloadUrl': 'javascript:alert(1)'}).downloadUrl, isNull);
      expect(AppUpdateInfo.fromMap({'downloadUrl': 'https://'}).downloadUrl, isNull);
      expect(AppUpdateInfo.fromMap({'downloadUrl': 'https://example.org/x'}).downloadUrl, 'https://example.org/x');
    });

    test('a very long note is shortened', () {
      expect(AppUpdateInfo.fromMap({'message': 'x' * 500}).message!.length, 300);
    });
  });

  group('What the installed build shows', () {
    const info = AppUpdateInfo(latestBuild: 5, minBuild: 3);

    test('below the oldest allowed build: required', () {
      expect(info.urgencyFor(2), UpdateUrgency.required);
    });

    test('between: optional', () {
      expect(info.urgencyFor(3), UpdateUrgency.optional);
      expect(info.urgencyFor(4), UpdateUrgency.optional);
    });

    test('newest or a newer test build: nothing', () {
      expect(info.urgencyFor(5), UpdateUrgency.none);
      expect(info.urgencyFor(9), UpdateUrgency.none);
    });

    test('unknown installed build (e.g. tests, odd platforms): nothing', () {
      expect(info.urgencyFor(null), UpdateUrgency.none);
      expect(parseBuildNumber(''), isNull);
      expect(parseBuildNumber('abc'), isNull);
      expect(parseBuildNumber('0'), isNull);
      expect(parseBuildNumber(' 3 '), 3);
    });
  });

  group('"Later"', () {
    final now = DateTime(2026, 12, 6, 10);

    test('hides the suggestion for this build for a few days', () {
      final until = now.add(updateSnooze);
      expect(isUpdateSnoozed(latestBuild: 5, snoozedBuild: 5, snoozedUntil: until, now: now), isTrue);
      expect(isUpdateSnoozed(latestBuild: 5, snoozedBuild: 5, snoozedUntil: until, now: until), isFalse);
    });

    test('a newer build is suggested at once', () {
      expect(isUpdateSnoozed(latestBuild: 6, snoozedBuild: 5, snoozedUntil: now.add(updateSnooze), now: now), isFalse);
    });

    test('never put off', () {
      expect(isUpdateSnoozed(latestBuild: 6, snoozedBuild: null, snoozedUntil: null, now: now), isFalse);
    });
  });
}
