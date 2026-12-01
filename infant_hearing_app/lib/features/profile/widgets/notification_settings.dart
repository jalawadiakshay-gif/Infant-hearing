import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/reminder_planner.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';

/// Profile → notifications: one main switch and a switch per kind of
/// reminder (only the kinds that apply to the signed-in role).
class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key, required this.isAsha});

  final bool isAsha;

  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> with WidgetsBindingObserver {
  final NotificationService _service = NotificationService.instance;
  bool? _allowedByPhone;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPhoneSetting();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the phone's settings: show the current state.
    if (state == AppLifecycleState.resumed) _checkPhoneSetting();
  }

  Future<void> _checkPhoneSetting() async {
    final allowed = await _service.permissionGranted();
    if (mounted) setState(() => _allowedByPhone = allowed);
  }

  static (String, String) _texts(ReminderCategory c) => switch (c) {
        ReminderCategory.care => ('chCare', 'chCareDesc'),
        ReminderCategory.referrals => ('chReferrals', 'chReferralsDesc'),
        ReminderCategory.milestones => ('chMilestones', 'chMilestonesDesc'),
        ReminderCategory.work => ('chWork', 'chWorkDesc'),
        ReminderCategory.uploads => ('chUploads', 'chUploadsDesc'),
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final categories = widget.isAsha ? ashaReminderCategories : parentReminderCategories;
    final on = _service.enabled;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(l.tr('notifAll')),
          subtitle: Text(l.tr('notifAllSub')),
          value: on,
          onChanged: (v) async {
            await _service.setEnabled(v);
            await _checkPhoneSetting();
          },
        ),
        if (on && _allowedByPhone == false)
          ListTile(
            leading: const Icon(Icons.notifications_off_outlined, color: AppColors.warning),
            title: Text(l.tr('notifBlocked')),
            trailing: TextButton(
              onPressed: () async {
                await _service.requestPermission();
                await _checkPhoneSetting();
              },
              child: Text(l.tr('notifAskAllow')),
            ),
          ),
        if (on)
          for (final c in categories)
            SwitchListTile(
              contentPadding: const EdgeInsetsDirectional.only(start: 72, end: 16),
              title: Text(l.tr(_texts(c).$1)),
              subtitle: Text(l.tr(_texts(c).$2)),
              value: _service.isCategoryOn(c),
              onChanged: (v) async {
                await _service.setCategory(c, v);
                if (mounted) setState(() {});
              },
            ),
      ],
    );
  }
}
