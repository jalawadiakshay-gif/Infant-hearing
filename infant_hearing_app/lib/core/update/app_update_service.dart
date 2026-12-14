import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_update.dart';

/// Watches Firestore `config/app` and tells the app whether the installed
/// build should be updated. Works before sign-in and offline (the last known
/// document is kept in the Firestore cache). Any failure means "no prompt".
class AppUpdateService extends ChangeNotifier {
  AppUpdateService({FirebaseFirestore? firestore}) : _db = firestore;

  final FirebaseFirestore? _db;
  static const _kSnoozedBuild = 'update.snoozedBuild';
  static const _kSnoozedUntil = 'update.snoozedUntil';

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  AppUpdateInfo _info = AppUpdateInfo.empty;
  int? _currentBuild;
  String _currentVersion = '';
  int? _snoozedBuild;
  DateTime? _snoozedUntil;

  AppUpdateInfo get info => _info;
  String get currentVersion => _currentVersion;
  UpdateUrgency get urgency => _info.urgencyFor(_currentBuild);

  /// Show the "new version available" banner (not put off with "Later").
  bool get showSuggestion =>
      urgency == UpdateUrgency.optional &&
      !isUpdateSnoozed(
        latestBuild: _info.latestBuild,
        snoozedBuild: _snoozedBuild,
        snoozedUntil: _snoozedUntil,
        now: DateTime.now(),
      );

  Future<void> start() async {
    try {
      final p = await PackageInfo.fromPlatform();
      _currentBuild = parseBuildNumber(p.buildNumber);
      _currentVersion = p.version;
      final prefs = await SharedPreferences.getInstance();
      _snoozedBuild = prefs.getInt(_kSnoozedBuild);
      final until = prefs.getInt(_kSnoozedUntil);
      _snoozedUntil = until == null ? null : DateTime.fromMillisecondsSinceEpoch(until);
    } catch (e) {
      debugPrint('[AppUpdate] version unknown: $e');
      return; // unknown build: never prompt
    }
    _started = true;
    _listen();
  }

  bool _started = false;

  void _listen() {
    _sub = (_db ?? FirebaseFirestore.instance).collection('config').doc('app').snapshots().listen(
      (doc) {
        _info = AppUpdateInfo.fromMap(doc.data());
        notifyListeners();
      },
      onError: (Object e) => debugPrint('[AppUpdate] config not readable: $e'),
    );
  }

  /// Listens again after Firestore was stopped and started (its local copy
  /// is cleared when an account is deleted): a listener stops with it.
  Future<void> restart() async {
    if (!_started) return;
    final old = _sub;
    _sub = null;
    try {
      await old?.cancel();
    } catch (_) {}
    _listen();
  }

  /// "Later": hide the suggestion for this build for a few days.
  Future<void> snooze() async {
    final build = _info.latestBuild;
    if (build == null) return;
    _snoozedBuild = build;
    _snoozedUntil = DateTime.now().add(updateSnooze);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kSnoozedBuild, build);
      await prefs.setInt(_kSnoozedUntil, _snoozedUntil!.millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('[AppUpdate] could not save "later": $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
