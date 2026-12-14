import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'core/providers/language_provider.dart';
import 'core/providers/app_provider.dart';
import 'core/providers/navigation_provider.dart';
import 'core/services/tts_service.dart';
import 'core/services/notification_service.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/services/device_account_store.dart';
import 'features/baby/providers/baby_provider.dart';
import 'features/chatbot/providers/chatbot_provider.dart';
import 'features/chatbot/services/speech_service.dart';
import 'features/parent/providers/parent_provider.dart';
import 'features/questionnaire/providers/questionnaire_provider.dart';
import 'features/asha/providers/asha_provider.dart';
import 'features/care/providers/care_provider.dart';
import 'features/boa/presentation/controllers/boa_controller.dart';
import 'shared/services/local_storage_service.dart';
import 'data/services/v2/app_firestore_service.dart';
import 'data/services/v2/media_upload_queue.dart';
import 'package:infant_hearing_app/features/records/services/screening_report_archive.dart';
import 'package:infant_hearing_app/core/notifications/reminder_coordinator.dart';
import 'package:infant_hearing_app/core/update/app_update_service.dart';
import 'package:infant_hearing_app/core/account/local_data_wipe.dart';
import 'package:infant_hearing_app/core/diagnostics/crash_reports.dart';
import 'app.dart';

void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();

    // ── 0. Firebase Initialization ─────────────────────────────────────────
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Crash reports from field phones (release builds only).
    await CrashReports.start();

    // Enable Firestore offline persistence
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    // ── 1. Infrastructure & Core Services ──────────────────────────────────
    await NotificationService.instance.initialize();

    final storage = LocalStorageService();
    await storage.initialize();

    final langProvider = LanguageProvider();
    await langProvider.initialize();

    final tts = TtsService();
    await tts.initialize();
    try {
      await tts.setLanguage(langProvider.ttsLocale);
    } catch (e) {
      debugPrint('Main: TTS Language set error: $e');
    }

    // Voice input is set up on the first tap of the chatbot mic — that is
    // when Android asks for the microphone, never at app launch.
    final speech = SpeechService();

    // ── 2. Firebase Services (V2 Architecture) ────────────────────────────
    // "Please update" prompt (newest / oldest allowed build, set on the
    // admin dashboard). Started at once: it also works before sign-in.
    final appUpdate = AppUpdateService();
    unawaited(appUpdate.start());

    final appFirestoreService = AppFirestoreService();
    // Retries screening videos/PDFs that could not upload (e.g. offline).
    final mediaUploadQueue = MediaUploadQueue(appFirestoreService)..start();
    // Stores the clinical PDF of every screening in Firebase for the doctor.
    final reportArchive = ScreeningReportArchive(
      queue: mediaUploadQueue,
      screeningsByUser: appFirestoreService.getScreeningsByUser,
    );

    // ── 3. Providers ──────────────────────────────────────────────────────
    // The account last used on this phone: signing in again works offline.
    final deviceAccounts = await DeviceAccountStore.open();
    // Started below, once it knows how to clear a deleted account's data.
    final authProvider = AuthProvider(
      firestoreService: appFirestoreService,
      deviceAccounts: deviceAccounts,
    );
    final parentProvider = ParentProvider(firestoreService: appFirestoreService);
    final babyProvider = BabyProvider(firestoreService: appFirestoreService);

    // ASHA provider
    final ashaProvider = AshaProvider(
      firestoreService: appFirestoreService,
      auth: authProvider,
    );

    // Follow-ups, referrals and on-device reminders (both roles).
    final careProvider = CareProvider(firestoreService: appFirestoreService);

    final appProvider = AppProvider(
      authProvider: authProvider,
      parentProvider: parentProvider,
      babyProvider: babyProvider,
      ashaProvider: ashaProvider,
      careProvider: careProvider,
      firestoreService: appFirestoreService,
    );

    // An account deleted on the admin dashboard: once the app learns of it
    // (with internet), its records and files are removed from this phone.
    authProvider.onAccountDeleted = LocalDataWipe(
      endSession: appProvider.endSession,
      uploads: mediaUploadQueue,
      restartUpdateCheck: appUpdate.restart,
    ).run;
    authProvider.start();

    // Notifications: planned on the phone from the app's own data, so they
    // work offline and keep child health data on the device.
    ReminderCoordinator(
      app: appProvider,
      babies: babyProvider,
      care: careProvider,
      language: langProvider,
      uploads: mediaUploadQueue,
    ).start();

    // Earlier screenings without a stored report get one (background).
    appProvider.onSessionReady = (uid) => reportArchive.backfill(
          uid: uid,
          childById: babyProvider.childById,
        );

    // Loads the profile + children in the background; the router shows the
    // splash screen until it finishes (offline-safe, never blocks launch).
    unawaited(appProvider.initializeApp());

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: langProvider),
          ChangeNotifierProvider.value(value: tts),
          ChangeNotifierProvider.value(value: speech),
          ChangeNotifierProvider.value(value: storage),
          ChangeNotifierProvider.value(value: appProvider),
          ChangeNotifierProvider.value(value: ashaProvider),
          ChangeNotifierProvider.value(value: careProvider),
          ChangeNotifierProvider(create: (_) => NavigationProvider()),
          ChangeNotifierProvider.value(value: appUpdate),
          Provider.value(value: appFirestoreService),
          Provider.value(value: mediaUploadQueue),
          Provider.value(value: reportArchive),

          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: parentProvider),
          ChangeNotifierProvider.value(value: babyProvider),

          ChangeNotifierProvider(
            create: (ctx) => QuestionnaireProvider(
              firestoreService: appFirestoreService,
              storage: ctx.read<LocalStorageService>(),
            ),
          ),
          ChangeNotifierProvider(
            // Camera/mic are opened by BoaTestScreen on entry — never at app
            // launch (privacy + battery).
            create: (ctx) => BoaController(
              firestoreService: appFirestoreService,
              uploadQueue: mediaUploadQueue,
              ttsService: tts,
            ),
          ),
          ChangeNotifierProvider(create: (_) => ChatbotProvider()),
        ],
        child: const InfantHearingApp(),
      ),
    );
  } catch (e, stack) {
    debugPrint('FATAL ERROR in main(): $e');
    debugPrint(stack.toString());
    unawaited(CrashReports.startFailed(e, stack));

    // Minimal fallback app if everything fails
    runApp(MaterialApp(home: Scaffold(body: Center(child: Text('Fatal Error: $e')))));
  }
}
