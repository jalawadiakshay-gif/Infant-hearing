import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../notifications/reminder_planner.dart';

/// What a tapped notification should open.
class NotificationTap {
  const NotificationTap({required this.route, this.childId});

  /// One of [ReminderRoute].
  final String route;
  final String? childId;

  static NotificationTap? tryParse(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final map = jsonDecode(payload) as Map<String, dynamic>;
      final route = map['r'];
      if (route is! String || route.isEmpty) return null;
      final child = map['c'];
      return NotificationTap(route: route, childId: child is String && child.isNotEmpty ? child : null);
    } catch (_) {
      return null;
    }
  }
}

/// Local (on-device) notifications. Works fully offline — important for ASHA
/// workers in low-connectivity areas — and keeps child health data on the
/// phone. What to show is decided by [ReminderPlanner]; this class shows it.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _enabledKey = 'notifications_enabled_v2';
  static const _legacyEnabledKey = 'followup_reminders_enabled';
  static const _askedKey = 'notifications_permission_asked';
  static String _categoryKey(ReminderCategory c) => 'notifications_category_${c.name}';

  /// Monochrome status-bar icon (res/drawable*/ic_stat_notify.png).
  static const _icon = 'ic_stat_notify';
  static const _accent = Color(0xFF0B63B6);
  static const _legacyChannelId = 'followup_reminders';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _enabled = true;
  final Map<ReminderCategory, bool> _categories = {for (final c in ReminderCategory.values) c: true};

  /// The latest tapped notification, until the app shell has opened it.
  final ValueNotifier<NotificationTap?> taps = ValueNotifier(null);

  /// Bumped whenever a switch changes, so the reminders are re-planned.
  final ValueNotifier<int> settingsRevision = ValueNotifier(0);

  bool get enabled => _enabled;
  bool isCategoryOn(ReminderCategory c) => _categories[c] ?? true;
  bool isActive(ReminderCategory c) => _enabled && isCategoryOn(c);

  Future<void> initialize() async {
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(settings, onDidReceiveNotificationResponse: _onTap);

      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? prefs.getBool(_legacyEnabledKey) ?? true;
      for (final c in ReminderCategory.values) {
        _categories[c] = prefs.getBool(_categoryKey(c)) ?? true;
      }

      // Opened from a notification while the app was closed.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        taps.value = NotificationTap.tryParse(launch!.notificationResponse?.payload);
      }

      // The first version used one English-only channel; categories replace it.
      await _android?.deleteNotificationChannel(_legacyChannelId);
      _ready = true;
    } catch (e) {
      debugPrint('[NotificationService] init failed: $e');
    }
  }

  void _onTap(NotificationResponse response) {
    final tap = NotificationTap.tryParse(response.payload);
    if (tap != null) taps.value = tap;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  // ── Permission ──────────────────────────────────────────────────────────────

  /// Whether the phone currently allows this app's notifications.
  Future<bool> permissionGranted() async {
    if (!_ready) return false;
    try {
      final android = _android;
      if (android != null) return await android.areNotificationsEnabled() ?? false;
      final ios = _ios;
      if (ios != null) return (await ios.checkPermissions())?.isEnabled ?? false;
    } catch (e) {
      debugPrint('[NotificationService] permission check failed: $e');
    }
    return false;
  }

  /// True once: notifications are not allowed yet and we have not asked.
  Future<bool> shouldAskPermission() async {
    if (!_ready || !_enabled) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return false;
    return !await permissionGranted();
  }

  Future<void> markPermissionAsked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_askedKey, true);
  }

  /// Shows the system permission prompt (Android 13+ / iOS).
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    await markPermissionAsked();
    try {
      final android = _android;
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _ios;
      if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    } catch (e) {
      debugPrint('[NotificationService] permission request failed: $e');
    }
    return false;
  }

  // ── Switches ────────────────────────────────────────────────────────────────

  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (!enabled) await cancelAll();
    if (enabled) await requestPermission();
    settingsRevision.value++;
  }

  Future<void> setCategory(ReminderCategory category, bool on) async {
    _categories[category] = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_categoryKey(category), on);
    settingsRevision.value++;
  }

  // ── Scheduling ──────────────────────────────────────────────────────────────

  /// Makes the scheduled notifications exactly [plan]: new ones are added,
  /// changed ones replaced, and anything no longer planned is cancelled.
  Future<void> apply(List<PlannedReminder> plan, Translate t) async {
    if (!_ready) return;
    try {
      await _updateChannels(t);
      final wanted = plan.where((r) => isActive(r.category)).toList();
      final ids = {for (final r in wanted) idFor(r.key)};
      final pending = await _plugin.pendingNotificationRequests();
      final existing = {for (final p in pending) p.id: p.payload};
      for (final p in pending) {
        if (!ids.contains(p.id)) await _plugin.cancel(p.id);
      }
      for (final r in wanted) {
        final id = idFor(r.key);
        final payload = encodePayload(r);
        if (existing[id] == payload) continue; // already scheduled, unchanged
        await _plugin.zonedSchedule(
          id,
          r.title,
          r.body,
          // The absolute instant matters, not the zone name: converting to UTC
          // keeps the reminder correct without knowing the device's zone.
          tz.TZDateTime.from(r.at, tz.UTC),
          _details(r, t),
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      }
    } catch (e) {
      debugPrint('[NotificationService] apply failed: $e');
    }
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// Payload: what to open, plus a fingerprint of when/what, so unchanged
  /// reminders are not rescheduled on every re-plan.
  static String encodePayload(PlannedReminder r) => jsonEncode({
        'r': r.route,
        if (r.childId != null) 'c': r.childId,
        'v': fnv1a('${r.at.toIso8601String()}|${r.title}|${r.body}').toRadixString(36),
      });

  /// Stable notification ID for a reminder key (same on every app start).
  static int idFor(String key) => fnv1a(key) & 0x7fffffff;

  /// 32-bit FNV-1a hash (stable across runs, unlike String.hashCode).
  static int fnv1a(String s) {
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(s)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  // ── Channels ────────────────────────────────────────────────────────────────

  static String channelId(ReminderCategory c) => 'bs_${c.name}';

  static (String, String) _channelText(ReminderCategory c) => switch (c) {
        ReminderCategory.care => ('chCare', 'chCareDesc'),
        ReminderCategory.referrals => ('chReferrals', 'chReferralsDesc'),
        ReminderCategory.milestones => ('chMilestones', 'chMilestonesDesc'),
        ReminderCategory.work => ('chWork', 'chWorkDesc'),
        ReminderCategory.uploads => ('chUploads', 'chUploadsDesc'),
      };

  static Importance _importance(ReminderCategory c) => switch (c) {
        ReminderCategory.care || ReminderCategory.referrals => Importance.high,
        _ => Importance.defaultImportance,
      };

  /// Creates the channels, or renames them after a language change.
  Future<void> _updateChannels(Translate t) async {
    final android = _android;
    if (android == null) return;
    for (final c in ReminderCategory.values) {
      final (name, description) = _channelText(c);
      await android.createNotificationChannel(AndroidNotificationChannel(
        channelId(c),
        t(name),
        description: t(description),
        importance: _importance(c),
      ));
    }
  }

  NotificationDetails _details(PlannedReminder r, Translate t) {
    final (name, description) = _channelText(r.category);
    final high = _importance(r.category) == Importance.high;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId(r.category),
        t(name),
        channelDescription: t(description),
        importance: _importance(r.category),
        priority: high ? Priority.high : Priority.defaultPriority,
        icon: _icon,
        color: _accent,
        category: AndroidNotificationCategory.reminder,
        // Locked screen: the phone hides the text if the user chose that.
        visibility: NotificationVisibility.private,
        styleInformation: BigTextStyleInformation(r.body),
      ),
      iOS: DarwinNotificationDetails(threadIdentifier: r.category.name),
    );
  }
}
