import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/services/v2/app_firestore_service.dart';
import '../../../data/services/v2/media_upload_queue.dart';
import '../../../shared/widgets/clinical_widgets.dart';

/// Shows whether the worker's records have reached the server and lets her
/// push pending session videos / reports with one tap.
class SyncStatusCard extends StatefulWidget {
  const SyncStatusCard({super.key});

  @override
  State<SyncStatusCard> createState() => _SyncStatusCardState();
}

class _SyncStatusCardState extends State<SyncStatusCard> {
  static const _lastSyncKey = 'last_full_sync_at';

  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _online = true;
  int _pendingUploads = 0;
  DateTime? _lastSync;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _sub = Connectivity().onConnectivityChanged.listen((r) {
      final online = r.any((c) => c != ConnectivityResult.none);
      if (mounted && online != _online) setState(() => _online = online);
      if (online) _refresh();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return; // also called after long waits in _syncNow
    final queue = context.read<MediaUploadQueue>();
    final fs = context.read<AppFirestoreService>();
    final online = await fs.isOnline();
    final pending = (await queue.pending()).length;
    DateTime? last;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_lastSyncKey);
      if (ms != null) last = DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _online = online;
      _pendingUploads = pending;
      _lastSync = last;
    });
  }

  Future<void> _syncNow() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final queue = context.read<MediaUploadQueue>();
    final fs = context.read<AppFirestoreService>();
    if (!await fs.isOnline()) {
      messenger.showSnackBar(SnackBar(content: Text(l.tr('syncOffline'))));
      return;
    }
    if (!mounted) return;
    setState(() => _syncing = true);
    await queue.processPending();
    final ok = await fs.waitForSync();
    if (ok) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_lastSyncKey, DateTime.now().millisecondsSinceEpoch);
      } catch (_) {}
    }
    await _refresh();
    if (!mounted) return;
    setState(() => _syncing = false);
    messenger.showSnackBar(SnackBar(
      content: Text(ok && _pendingUploads == 0 ? l.tr('syncDone') : l.tr('syncPartial')),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (icon, color, title) = !_online
        ? (Icons.cloud_off_rounded, AppColors.textSecondary, l.tr('syncStateOffline'))
        : _pendingUploads > 0
            ? (Icons.cloud_upload_rounded, AppColors.warning, l.tr('syncStatePending', {'n': _pendingUploads}))
            : (Icons.cloud_done_rounded, AppColors.success, l.tr('syncStateOk'));
    final last = _lastSync == null
        ? l.tr('syncNever')
        : l.tr('syncLast', {'time': DateFormat('d MMM, h:mm a').format(_lastSync!)});

    return ClinicalCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: AppSpacing.m),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.subheading1.copyWith(fontSize: 15, color: color)),
                Text(last, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          _syncing
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
              : TextButton.icon(
                  onPressed: _syncNow,
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: Text(l.tr('syncNow')),
                ),
        ],
      ),
    );
  }
}
