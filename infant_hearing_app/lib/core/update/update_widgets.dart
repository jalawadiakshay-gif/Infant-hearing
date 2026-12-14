import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../localization/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_update.dart';
import 'app_update_service.dart';

Future<void> _openDownload(BuildContext context, String? url) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final uri = url == null ? null : Uri.tryParse(url);
  var ok = false;
  if (uri != null) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
  }
  if (!ok) messenger?.showSnackBar(SnackBar(content: Text(l.tr('updateOpenFailed'))));
}

/// Wraps the whole app: when this build is older than the oldest one the
/// programme still allows, only the "please update" page is shown. Records
/// waiting to upload keep syncing in the background meanwhile.
class UpdateGate extends StatelessWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final update = context.watch<AppUpdateService>();
    if (update.urgency != UpdateUrgency.required) return child;
    return UpdateRequiredScreen(info: update.info, currentVersion: update.currentVersion);
  }
}

class UpdateRequiredScreen extends StatelessWidget {
  final AppUpdateInfo info;
  final String currentVersion;
  const UpdateRequiredScreen({super.key, required this.info, required this.currentVersion});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final url = info.downloadUrl;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.system_update_rounded, size: 64, color: AppColors.primary),
                  const SizedBox(height: AppSpacing.l),
                  Text(l.tr('updateRequiredTitle'), style: AppTextStyles.h2, textAlign: TextAlign.center),
                  const SizedBox(height: AppSpacing.m),
                  Text(
                    l.tr('updateRequiredBody', {'current': currentVersion.isEmpty ? '—' : currentVersion}),
                    style: AppTextStyles.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  if (info.message != null) ...[
                    const SizedBox(height: AppSpacing.m),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.m),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceInfo,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusM),
                      ),
                      child: Text(info.message!, style: AppTextStyles.bodyMedium),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  if (url != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: () => _openDownload(context, url),
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        info.latestVersion == null
                            ? l.tr('updateDownload')
                            : '${l.tr('updateDownload')} (${info.latestVersion})',
                      ),
                    )
                  else
                    Text(l.tr('updateNoLink'), style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "A new version is available" strip above the bottom navigation, with
/// Update and Later. Shown only on the main tabs, never during a test.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final update = context.watch<AppUpdateService>();
    if (!update.showSuggestion) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final info = update.info;
    return Material(
      color: AppColors.surfaceInfo,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, 4, AppSpacing.s, 4),
        child: Row(
          children: [
            const Icon(Icons.system_update_rounded, color: AppColors.primary, size: 20),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: Text(
                info.latestVersion == null
                    ? l.tr('updateAvailable')
                    : l.tr('updateAvailableVersion', {'version': info.latestVersion!}),
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(onPressed: update.snooze, child: Text(l.tr('updateLater'))),
            if (info.downloadUrl != null)
              FilledButton(
                style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _openDownload(context, info.downloadUrl),
                child: Text(l.tr('updateNow')),
              ),
          ],
        ),
      ),
    );
  }
}

/// Profile: the newer version stays offered here after "Later".
class UpdateLink extends StatelessWidget {
  const UpdateLink({super.key});

  @override
  Widget build(BuildContext context) {
    final update = context.watch<AppUpdateService>();
    final info = update.info;
    if (update.urgency != UpdateUrgency.optional || info.downloadUrl == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return TextButton.icon(
      onPressed: () => _openDownload(context, info.downloadUrl),
      icon: const Icon(Icons.system_update_rounded, size: 18),
      label: Text(
        info.latestVersion == null ? l.tr('updateAvailable') : l.tr('updateAvailableVersion', {'version': info.latestVersion!}),
        textAlign: TextAlign.center,
      ),
    );
  }
}
