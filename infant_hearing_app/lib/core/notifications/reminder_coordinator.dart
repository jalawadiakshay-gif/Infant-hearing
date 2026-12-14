import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/services/v2/media_upload_queue.dart';
import '../../features/baby/providers/baby_provider.dart';
import '../../features/care/providers/care_provider.dart';
import '../localization/app_localizations.dart';
import '../providers/app_provider.dart';
import '../providers/language_provider.dart';
import '../services/notification_service.dart';
import 'reminder_planner.dart';

/// Keeps the scheduled notifications in step with the app's data.
///
/// Re-plans (debounced) whenever babies, visits, referrals, pending uploads,
/// the language or a notification switch change, and each time the app is
/// opened — so a finished task stops reminding and texts follow the chosen
/// language. CareProvider already holds the visits and referrals that others
/// add for the user's babies (a parent is reminded of the visits the ASHA
/// worker scheduled, and an ASHA worker of those of babies assigned to them).
class ReminderCoordinator with WidgetsBindingObserver {
  ReminderCoordinator({
    required AppProvider app,
    required BabyProvider babies,
    required CareProvider care,
    required LanguageProvider language,
    required MediaUploadQueue uploads,
    NotificationService? notifications,
  })  : _app = app,
        _babies = babies,
        _care = care,
        _language = language,
        _uploads = uploads,
        _notifications = notifications ?? NotificationService.instance;

  final AppProvider _app;
  final BabyProvider _babies;
  final CareProvider _care;
  final LanguageProvider _language;
  final MediaUploadQueue _uploads;
  final NotificationService _notifications;

  Timer? _debounce;
  bool _running = false;
  bool _again = false;
  AppLocalizations? _strings;

  void start() {
    _app.addListener(_onChange);
    _babies.addListener(_onChange);
    _care.addListener(_onChange);
    _language.addListener(_onChange);
    _uploads.pendingCount.addListener(_onChange);
    _notifications.settingsRevision.addListener(_onChange);
    WidgetsBinding.instance.addObserver(this);
    _onChange();
  }

  void dispose() {
    _debounce?.cancel();
    _app.removeListener(_onChange);
    _babies.removeListener(_onChange);
    _care.removeListener(_onChange);
    _language.removeListener(_onChange);
    _uploads.pendingCount.removeListener(_onChange);
    _notifications.settingsRevision.removeListener(_onChange);
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Opening the app moves the ASHA summary and its counts forward.
    if (state == AppLifecycleState.resumed) _onChange();
  }

  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), _plan);
  }

  Future<AppLocalizations> _l10n() async {
    final code = _language.languageCode;
    final cached = _strings;
    if (cached != null && cached.locale.languageCode == code) return cached;
    final l = AppLocalizations(Locale(code));
    await l.load();
    return _strings = l;
  }

  Future<void> _plan() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      // Session still loading: keep what is scheduled (works offline).
      if (!_app.isInitialized) return;
      final l = await _l10n();
      if (!_app.authProvider.isAuthenticated) {
        await _notifications.apply(const [], l.tr); // signed out: nothing scheduled
        return;
      }
      // Re-plan only from complete data, so a slow start never cancels
      // reminders that are still due.
      if (!_dataReady) return;
      final isAsha = _app.isAsha;
      final plan = ReminderPlanner.plan(
        ReminderInputs(
          isAsha: isAsha,
          children: _babies.babies,
          followups: _care.allFollowups,
          referrals: _care.referrals,
          pendingUploads: _uploads.pendingCount.value,
          now: DateTime.now(),
        ),
        l.tr,
      );
      await _notifications.apply(plan, l.tr);
    } catch (e) {
      debugPrint('[Reminders] planning failed: $e');
    } finally {
      _running = false;
      if (_again) {
        _again = false;
        _onChange();
      }
    }
  }

  // Re-plan only from complete data: the babies, and the visits and
  // referrals of the user and of every watched baby.
  bool get _dataReady => _babies.isLoaded && _care.isLoaded;
}
