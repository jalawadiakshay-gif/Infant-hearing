import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/work_alerts.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../shared/utils/contact_actions.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../baby/providers/baby_provider.dart';
import '../../care/providers/care_provider.dart';
import '../../records/screening_launcher.dart';
import '../widgets/sync_status_card.dart';

/// Everything that needs the ASHA worker's attention, most urgent first.
class AshaAlertsScreen extends StatelessWidget {
  const AshaAlertsScreen({super.key});

  /// Number of alerts (used for the badge on the dashboard bell).
  static int countFor(BabyProvider babies, CareProvider care) => WorkAlerts.compute(
        children: babies.babies,
        openFollowups: care.openFollowups,
        referrals: care.referrals,
      ).length;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final babies = context.watch<BabyProvider>();
    final care = context.watch<CareProvider>();
    final alerts = WorkAlerts.compute(
      children: babies.babies,
      openFollowups: care.openFollowups,
      referrals: care.referrals,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l.tr('alertsTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          const SyncStatusCard(),
          const SizedBox(height: AppSpacing.l),
          if (alerts.isEmpty)
            EmptyState(
              icon: Icons.notifications_none_rounded,
              title: l.tr('alertsEmptyTitle'),
              message: l.tr('alertsEmptyBody'),
            )
          else ...[
            SectionHeader(title: l.tr('alertsCount', {'n': alerts.length})),
            for (final a in alerts) ...[
              _AlertTile(alert: a, child: babies.childById(a.childId)),
              const SizedBox(height: AppSpacing.s),
            ],
          ],
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final WorkAlert alert;
  final Child? child;
  const _AlertTile({required this.alert, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = alert;
    final c = child;
    final color = a.severity == AlertSeverity.high ? AppColors.error : AppColors.warning;
    final date = DateFormat('d MMM yyyy').format(a.date);
    final (icon, title, detail) = switch (a.kind) {
      AlertKind.visitOverdue => (Icons.event_busy_rounded, l.tr('alertVisitOverdue'), l.tr('alertVisitOverdueBody', {'date': date, 'n': a.days})),
      AlertKind.visitToday => (Icons.today_rounded, l.tr('alertVisitToday'), l.tr('alertVisitTodayBody')),
      AlertKind.referralStale => (Icons.local_hospital_rounded, l.tr('alertReferralStale'), l.tr('alertReferralStaleBody', {'date': date, 'n': a.days})),
      AlertKind.notScreened => (Icons.hearing_disabled_rounded, l.tr('alertNotScreened'), l.tr('alertNotScreenedBody')),
      AlertKind.diagnosisOverdue => (Icons.biotech_rounded, l.tr('alertDiagnosisOverdue'), l.tr('alertDiagnosisOverdueBody')),
      AlertKind.interventionOverdue => (Icons.support_rounded, l.tr('alertInterventionOverdue'), l.tr('alertInterventionOverdueBody')),
    };

    return ClinicalCard(
      borderColor: color.withValues(alpha: 0.4),
      onTap: c == null ? null : () => ScreeningLauncher.detail(context, c),
      padding: const EdgeInsets.all(AppSpacing.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.s),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppSpacing.radiusS)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.subheading1.copyWith(fontSize: 15, color: color)),
                Text(
                  [if (c != null) c.name, if ((c?.village ?? '').isNotEmpty) c!.village!].join(' · '),
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(detail, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          if (c != null && ContactActions.canContact(c.parentPhone))
            IconButton(
              tooltip: l.tr('callParent'),
              icon: const Icon(Icons.call_rounded, color: AppColors.primary),
              onPressed: () => ContactActions.call(context, c.parentPhone),
            ),
        ],
      ),
    );
  }
}
