import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Crash reports from field phones (Firebase console → Crashlytics).
///
/// Only release builds report. Debug and profile builds keep the usual red
/// error screens and send nothing, so testing never mixes with reports from
/// the field (their Android manifests also keep the native crash catcher off
/// until this runs).
///
/// A report holds the error, its stack trace, the app version and the phone
/// model; Crashlytics also notes each app start to count crash-free sessions.
/// Nothing about the person is added: no user id, name, phone number or baby
/// record (the privacy note `privacyCrashReports` says so).
///
/// Android release builds upload their R8 mapping file (Crashlytics Gradle
/// plugin, android/app/build.gradle.kts), so Java/Kotlin frames are exact;
/// Dart stack traces are readable as they are because the app is not built
/// with `--obfuscate`.
abstract final class CrashReports {
  static bool _on = false;

  /// Call right after `Firebase.initializeApp`. Never throws: a problem here
  /// must not stop the app from starting.
  static Future<void> start() async {
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
      if (!kReleaseMode) return;

      // Errors inside Flutter: building screens, layout, taps.
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      // Errors that nothing caught in other code: futures, timers, plugins.
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
      _on = true;
    } catch (e) {
      debugPrint('CrashReports: not started: $e');
    }
  }

  /// The app could not start (the last resort in `main`).
  static Future<void> startFailed(Object error, StackTrace stack) async {
    if (!_on) return;
    try {
      await FirebaseCrashlytics.instance
          .recordError(error, stack, reason: 'app start failed', fatal: true);
    } catch (_) {
      // Nothing more can be done; the fallback screen still shows.
    }
  }
}
