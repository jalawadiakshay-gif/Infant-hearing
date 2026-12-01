import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/models/v2/followup.dart';
import '../../data/models/v2/referral.dart';
import '../../data/services/v2/app_firestore_service.dart';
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
/// language. Parents' visits and referrals are watched per baby, so they are
/// reminded even when an ASHA worker did the screening.
class ReminderCoordinator with WidgetsBindingObserver {
  ReminderCoordinator({
    required AppProvider app,
    required BabyProvider babies,
    required CareProvider care,
    required LanguageProvider language,
    required MediaUploadQueue uploads,
    required AppFirestoreService firestore,
    NotificationService? notifications,
  })  : _app = app,
        _babies = babies,
        _care = care,
        _language = language,
        _uploads = uploads,
        _fs = firestore,
        _notifications = notifications ?? NotificationService.instance;

  final AppProvider _app;
  final BabyProvider _babies;
  final CareProvider _care;
  final LanguageProvider _language;
  final MediaUploadQueue _uploads;
  final AppFirestoreService _fs;
  final NotificationService _notifications;

  final Map<String, StreamSubscription<List<Followup>>> _childFollowupSubs = {};
  final Map<String, StreamSubscription<List<Referral>>> _childReferralSubs = {};
  final Map<String, List<Followup>> _childFollowups = {};
  final Map<String, List<Referral>> _childReferrals = {};

  Timer? _debounce;
  bool _running = false;
  bool _again = false;
  AppLocalizations? _strings;

  void start() {
    _app.addListener(_onBabies);
    _babies.addListener(_onBabies);
    _care.addListener(_onChange);
    _language.addListener(_onChange);
    _uploads.pendingCount.addListener(_onChange);
    _notifications.settingsRevision.addListener(_onChange);
    WidgetsBinding.instance.addObserver(this);
    _onBabies();
  }

  void dispose() {
    _debounce?.cancel();
    _app.removeListener(_onBabies);
    _babies.removeListener(_onBabies);
    _care.removeListener(_onChange);
    _language.removeListener(_onChange);
    _uploads.pendingCount.removeListener(_onChange);
    _notifications.settingsRevision.removeListener(_onChange);
    WidgetsBinding.instance.removeObserver(this);
    _syncChildWatchers(const {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Opening the app moves the ASHA summary and its counts forward.
    if (state == AppLifecycleState.resumed) _onChange();
  }

  void _onBabies() {
    final parent = _app.isInitialized && !_app.isAsha;
    _syncChildWatchers(parent ? {for (final c in _babies.babies) c.childId} : const {});
    _onChange();
  }

  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), _plan);
  }

  /// Parents: watch visits and referrals of each of their babies.
  void _syncChildWatchers(Set<String> childIds) {
    for (final id in _childFollowupSubs.keys.toList()) {
      if (childIds.contains(id)) continue;
      _childFollowupSubs.remove(id)?.cancel();
      _childReferralSubs.remove(id)?.cancel();
      _childFollowups.remove(id);
      _childReferrals.remove(id);
    }
    for (final id in childIds) {
      if (_childFollowupSubs.containsKey(id)) continue;
      _childFollowupSubs[id] = _fs.getFollowupsForChild(id).listen((list) {
        _childFollowups[id] = list;
        _onChange();
      }, onError: (Object e) {
        debugPrint('[Reminders] visits of $id: $e');
        _childFollowups[id] ??= const [];
        _onChange();
      });
      _childReferralSubs[id] = _fs.getReferralsForChild(id).listen((list) {
        _childReferrals[id] = list;
        _onChange();
      }, onError: (Object e) {
        debugPrint('[Reminders] referrals of $id: $e');
        _childReferrals[id] ??= const [];
        _onChange();
      });
    }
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
          followups: isAsha ? _care.allFollowups : _merge(_care.allFollowups, _childFollowups.values, (f) => f.followupId),
          referrals: isAsha ? _care.referrals : _merge(_care.referrals, _childReferrals.values, (r) => r.referralId),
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

  bool get _dataReady {
    if (!_babies.isLoaded || !_care.isLoaded) return false;
    if (_app.isAsha) return true;
    return _babies.babies.every((c) => _childFollowups.containsKey(c.childId) && _childReferrals.containsKey(c.childId));
  }

  static List<T> _merge<T>(List<T> own, Iterable<List<T>> perChild, String Function(T) id) {
    final byId = <String, T>{for (final x in own) id(x): x};
    for (final list in perChild) {
      for (final x in list) {
        byId[id(x)] = x;
      }
    }
    return byId.values.toList();
  }
}
