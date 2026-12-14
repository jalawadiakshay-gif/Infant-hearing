import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/services/v2/media_upload_queue.dart';
import '../../features/boa/services/boa_session_recorder.dart';
import 'account_status.dart';

/// One part of removing an account's data from the phone.
typedef WipeStep = ({String name, Future<void> Function() run});

/// Removes from this phone everything an account left behind once the
/// account was deleted on the server (by the programme team, at the person's
/// request): its screens and reminders, the Firestore copy of its records
/// (with changes that can no longer be uploaded), report PDFs and session
/// videos waiting for upload, report PDFs that were shared, and the last
/// questionnaire result. The phone's own settings stay (language,
/// notification choices).
///
/// Runs after AuthProvider has signed the account out and forgotten it.
class LocalDataWipe {
  LocalDataWipe({
    required Future<void> Function() endSession,
    required MediaUploadQueue uploads,
    required Future<void> Function() restartUpdateCheck,
    Future<void> Function()? clearRecords,
    Future<Directory> Function()? videosFolder,
    Future<Directory> Function()? cacheFolder,
  })  : _endSession = endSession,
        _uploads = uploads,
        _restartUpdateCheck = restartUpdateCheck,
        _clearRecords = clearRecords ?? (() => clearFirestoreCache(FirebaseFirestore.instance)),
        _videosFolder = videosFolder ?? BoaSessionRecorder.videosFolder,
        _cacheFolder = cacheFolder ?? getTemporaryDirectory;

  final Future<void> Function() _endSession;
  final MediaUploadQueue _uploads;
  final Future<void> Function() _restartUpdateCheck;
  final Future<void> Function() _clearRecords;
  final Future<Directory> Function() _videosFolder;
  final Future<Directory> Function() _cacheFolder;

  /// Returns the names of the parts that could not be removed (logged).
  Future<List<String>> run() => runWipeSteps([
        (name: 'session', run: _endSession),
        (name: 'uploads', run: _uploads.clearAll),
        (name: 'videos', run: () async => deleteFolder(await _videosFolder())),
        (name: 'shared reports', run: () async => deleteSharedReports(await _cacheFolder())),
        (name: 'settings', run: () async => removeAccountPrefs(await SharedPreferences.getInstance())),
        (name: 'records', run: _clearRecords),
        // Firestore was restarted: listen again for "please update".
        (name: 'update check', run: _restartUpdateCheck),
      ]);
}

/// Runs every step in order, also after one fails, so one stuck file never
/// leaves the rest of the data on the phone. Returns the names of the steps
/// that failed.
Future<List<String>> runWipeSteps(List<WipeStep> steps) async {
  final failed = <String>[];
  for (final step in steps) {
    try {
      await step.run();
    } catch (e) {
      debugPrint('[Wipe] ${step.name} failed: $e');
      failed.add(step.name);
    }
  }
  if (failed.isEmpty) debugPrint('[Wipe] the deleted account\'s data was removed from this phone');
  return failed;
}

/// Removes the saved settings that belong to the account ([isAccountPref]).
Future<void> removeAccountPrefs(SharedPreferences prefs) async {
  for (final key in prefs.getKeys().where(isAccountPref).toList()) {
    await prefs.remove(key);
  }
}

/// Deletes a folder with everything in it (nothing happens if it is missing).
Future<void> deleteFolder(Directory dir) async {
  if (await dir.exists()) await dir.delete(recursive: true);
}

/// Report PDFs the app shared or printed: the printing plugin leaves them in
/// the app's cache folder (`share/<name>.pdf`, and temporary `printing…`
/// files). Other cache files stay.
Future<void> deleteSharedReports(Directory cache) async {
  await deleteFolder(Directory('${cache.path}${Platform.pathSeparator}share'));
  if (!await cache.exists()) return;
  await for (final entry in cache.list(followLinks: false)) {
    final name = entry.path.split(Platform.pathSeparator).last;
    if (entry is File && name.startsWith('printing')) await entry.delete();
  }
}

/// Firestore keeps one local copy for the whole app (records and changes not
/// uploaded yet). It can only be removed while Firestore is stopped; the app
/// starts it again on the next use.
Future<void> clearFirestoreCache(FirebaseFirestore db) async {
  for (var attempt = 1;; attempt++) {
    await db.terminate();
    try {
      await db.clearPersistence();
      return;
    } on FirebaseException catch (e) {
      // Something used Firestore in between and started it again: once more.
      if (attempt >= 2 || e.code != 'failed-precondition') rethrow;
    }
  }
}
