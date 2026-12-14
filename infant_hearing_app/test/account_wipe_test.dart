import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/account/account_status.dart';
import 'package:infant_hearing_app/core/account/local_data_wipe.dart';
import 'package:infant_hearing_app/data/services/v2/app_firestore_service.dart';
import 'package:infant_hearing_app/data/services/v2/media_upload_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Never uploads (the account is gone).
class _NoUploads implements ScreeningMediaUploader {
  @override
  Future<UploadResult> uploadScreeningMedia(String screeningId, {String? videoPath, Uint8List? pdfBytes}) async =>
      const UploadResult(pdfError: 'denied', videoError: 'denied');

  @override
  Future<void> attachScreeningMedia(String screeningId, {String? videoUrl, String? pdfUrl}) async {}
}

/// An account deleted on the server: what the phone does, and what it removes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('What the server says', () {
    test('deleted, turned off or password changed elsewhere, or no answer', () {
      expect(serverAccountStateFor('user-not-found'), ServerAccountState.deleted);
      expect(serverAccountStateFor('user-disabled'), ServerAccountState.ended);
      expect(serverAccountStateFor('user-token-expired'), ServerAccountState.ended);
      expect(serverAccountStateFor('invalid-user-token'), ServerAccountState.ended);
      expect(serverAccountStateFor('network-request-failed'), ServerAccountState.unknown);
      expect(serverAccountStateFor('too-many-requests'), ServerAccountState.unknown);
      expect(serverAccountStateFor(''), ServerAccountState.unknown);
    });

    test('checked again only after a while', () {
      final now = DateTime(2026, 12, 6, 10);
      expect(accountCheckDue(lastCheck: null, now: now), isTrue);
      expect(accountCheckDue(lastCheck: now.subtract(const Duration(minutes: 9)), now: now), isFalse);
      expect(accountCheckDue(lastCheck: now.subtract(accountCheckInterval), now: now), isTrue);
      // The phone's clock was set back: check rather than wait.
      expect(accountCheckDue(lastCheck: now.add(const Duration(hours: 1)), now: now), isTrue);
    });
  });

  group('Removing the data', () {
    late Directory tmp;

    setUp(() {
      SharedPreferences.setMockInitialValues({
        // The account's
        'questionnaire_completed': true,
        'questionnaire_scoring': '{"totalScore":3}',
        'questionnaire_age': 4,
        'last_full_sync_at': 1,
        'auth_token': 'old',
        // The phone's own settings
        'selected_language_code': 'kn',
        'notifications_enabled_v2': true,
        'notifications_category_visits': false,
        'update.snoozedBuild': 4,
      });
      tmp = Directory.systemTemp.createTempSync('wipe_test');
    });
    tearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    Directory dir(String name) => Directory('${tmp.path}${Platform.pathSeparator}$name')..createSync(recursive: true);
    File file(Directory d, String name) =>
        File('${d.path}${Platform.pathSeparator}$name')..writeAsStringSync('x', flush: true);

    test('only the account\'s saved settings are removed', () async {
      final prefs = await SharedPreferences.getInstance();
      await removeAccountPrefs(prefs);
      expect(prefs.getKeys(), {
        'selected_language_code',
        'notifications_enabled_v2',
        'notifications_category_visits',
        'update.snoozedBuild',
      });
    });

    test('shared report PDFs are deleted, other cache files stay', () async {
      final cache = dir('cache');
      final shared = file(dir('cache/share'), 'Baalshravya_BOA_Report_Asha.pdf');
      final temp = file(cache, 'printing123456.pdf');
      final other = file(cache, 'image_cache.bin');
      await deleteSharedReports(cache);
      expect(shared.existsSync(), isFalse);
      expect(temp.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      // Nothing there: nothing happens.
      await deleteSharedReports(Directory('${tmp.path}${Platform.pathSeparator}missing'));
    });

    test('every step runs, also after one fails', () async {
      final ran = <String>[];
      final failed = await runWipeSteps([
        (name: 'a', run: () async => ran.add('a')),
        (name: 'b', run: () async => throw StateError('stuck')),
        (name: 'c', run: () async => ran.add('c')),
      ]);
      expect(ran, ['a', 'c']);
      expect(failed, ['b']);
    });

    test('the upload queue forgets everything and deletes its files', () async {
      final reports = dir('reports');
      final video = file(dir('videos/child1'), 'BOA_1.mp4');
      final queue = MediaUploadQueue(_NoUploads(), isOnline: () async => false, reportsDir: () async => reports);
      await queue.enqueue(screeningId: 's1', pdfBytes: Uint8List.fromList([1, 2, 3]));
      await queue.enqueue(screeningId: 's2', videoPath: video.path);
      expect((await queue.pending()).length, 2);
      expect(reports.listSync(), isNotEmpty);

      await queue.clearAll();
      expect(await queue.pending(), isEmpty);
      expect(queue.pendingCount.value, 0);
      expect(reports.existsSync(), isFalse);
      expect(video.existsSync(), isFalse);
      expect((await SharedPreferences.getInstance()).containsKey('pending_media_uploads_v1'), isFalse);
    });

    test('the whole clean-up: session first, update check last, nothing left', () async {
      final calls = <String>[];
      final reports = dir('reports');
      final videos = dir('docs/BaalshravyaVideos');
      file(dir('docs/BaalshravyaVideos/child1'), 'BOA_1.mp4');
      final cache = dir('cache');
      final shared = file(dir('cache/share'), 'Referral_slip_Asha.pdf');
      final queue = MediaUploadQueue(_NoUploads(), isOnline: () async => false, reportsDir: () async => reports);
      await queue.enqueue(screeningId: 's1', pdfBytes: Uint8List.fromList([1]));

      final failed = await LocalDataWipe(
        endSession: () async => calls.add('session'),
        uploads: queue,
        restartUpdateCheck: () async => calls.add('update check'),
        clearRecords: () async {
          calls.add('records');
          throw StateError('Firestore busy');
        },
        videosFolder: () async => videos,
        cacheFolder: () async => cache,
      ).run();

      expect(calls, ['session', 'records', 'update check']);
      expect(failed, ['records']);
      expect(videos.existsSync(), isFalse);
      expect(shared.existsSync(), isFalse);
      expect(await queue.pending(), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('questionnaire_scoring'), isFalse);
      expect(prefs.getString('selected_language_code'), 'kn');
    });
  });
}
