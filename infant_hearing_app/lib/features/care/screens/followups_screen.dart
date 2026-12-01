import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../shared/utils/contact_actions.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../baby/providers/baby_provider.dart';
import '../../records/screening_launcher.dart';
import '../providers/care_provider.dart';
import '../widgets/care_sheets.dart';

/// Work list: follow-up visits (overdue → today → this week → later) and
/// referrals that still need action.
class FollowupsScreen extends StatelessWidget {
  final bool embedded;
  final int initialTab;

  const FollowupsScreen({super.key, this.embedded = false, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final care = context.watch<CareProvider>();
    final babies = context.watch<BabyProvider>();

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !embedded,
          title: Text(l.tr('careTitle')),
          bottom: TabBar(
            tabs: [
              Tab(text: '${l.tr('tabVisits')} (${care.openFollowups.length})'),
              Tab(text: '${l.tr('tabReferrals')} (${care.openReferrals.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _VisitsList(care: care, babies: babies),
            _ReferralsList(care: care, babies: babies),
          ],
        ),
      ),
    );
  }
}

class _VisitsList extends StatelessWidget {
  final CareProvider care;
  final BabyProvider babies;
  const _VisitsList({required this.care, required this.babies});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final open = care.openFollowups;
    if (open.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.event_available_rounded,
            title: l.tr('noVisitsTitle'),
            message: l.tr('noVisitsBody'),
          ),
        ),
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = today.add(const Duration(days: 8));
    final overdue = open.where((f) => f.isOverdue).toList();
    final dueToday = open.where((f) => f.isDueToday).toList();
    final week = open.where((f) => !f.isOverdue && !f.isDueToday && f.visitDate.isBefore(weekEnd)).toList();
    final later = open.where((f) => !f.visitDate.isBefore(weekEnd)).toList();

    Widget group(String title, List<Followup> items, Color color) {
      if (items.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.m, bottom: AppSpacing.s),
            child: Row(
              children: [
                Icon(Icons.circle, size: 10, color: color),
                const SizedBox(width: AppSpacing.s),
                Text('${title.toUpperCase()} (${items.length})', style: AppTextStyles.overline.copyWith(color: color)),
              ],
            ),
          ),
          for (final f in items) ...[
            _VisitCard(followup: f, child: babies.childById(f.childId)),
            const SizedBox(height: AppSpacing.s),
          ],
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.xxxl),
      children: [
        group(l.tr('groupOverdue'), overdue, AppColors.error),
        group(l.tr('groupToday'), dueToday, AppColors.warning),
        group(l.tr('groupThisWeek'), week, AppColors.primary),
        group(l.tr('groupLater'), later, AppColors.textSecondary),
      ],
    );
  }
}

class _VisitCard extends StatelessWidget {
  final Followup followup;
  final Child? child;
  const _VisitCard({required this.followup, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = followup;
    final c = child;
    final color = f.isOverdue ? AppColors.error : (f.isDueToday ? AppColors.warning : AppColors.primary);
    return ClinicalCard(
      onTap: c == null ? null : () => ScreeningLauncher.detail(context, c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChildAvatar(name: c?.name ?? '?', size: 40),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c?.name ?? l.tr('unknownChild'), style: AppTextStyles.subheading1),
                    Text(l.tr(followupPurposeKey(f.purpose)), style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(DateFormat('d MMM').format(f.visitDate),
                      style: AppTextStyles.subheading1.copyWith(color: color, fontSize: 15)),
                  if (f.isOverdue)
                    Text(l.tr('overdue'), style: AppTextStyles.caption.copyWith(color: color))
                  else if (f.isDueToday)
                    Text(l.tr('today'), style: AppTextStyles.caption.copyWith(color: color)),
                ],
              ),
            ],
          ),
          if (c != null && (c.village ?? '').isNotEmpty || (c?.parentPhone ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s),
            Text(
              [if ((c?.village ?? '').isNotEmpty) c!.village!, if ((c?.parentPhone ?? '').isNotEmpty) c!.parentPhone].join(' · '),
              style: AppTextStyles.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.s),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showCompleteFollowupSheet(context, f),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(l.tr('markDone')),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => rescheduleFollowup(context, f),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: Text(l.tr('reschedule')),
                ),
              ),
            ],
          ),
          if (c != null && ContactActions.canContact(c.parentPhone))
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => ContactActions.call(context, c.parentPhone),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: Text(l.tr('callParent')),
                ),
                TextButton.icon(
                  onPressed: () => sendVisitReminderSms(context, f, c),
                  icon: const Icon(Icons.sms_outlined, size: 18),
                  label: Text(l.tr('smsReminder')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReferralsList extends StatelessWidget {
  final CareProvider care;
  final BabyProvider babies;
  const _ReferralsList({required this.care, required this.babies});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final open = care.openReferrals;
    final closed = care.referrals.where((r) => r.status == 'resolved').toList();
    if (care.referrals.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.local_hospital_outlined,
            title: l.tr('noReferralsTitle'),
            message: l.tr('noReferralsBody'),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
      children: [
        if (open.isNotEmpty) ...[
          SectionHeader(title: l.tr('openReferrals')),
          for (final r in open) ...[
            _ReferralCard(referral: r, child: babies.childById(r.childId)),
            const SizedBox(height: AppSpacing.s),
          ],
        ],
        if (closed.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          SectionHeader(title: l.tr('closedReferrals')),
          for (final r in closed) ...[
            _ReferralCard(referral: r, child: babies.childById(r.childId)),
            const SizedBox(height: AppSpacing.s),
          ],
        ],
      ],
    );
  }
}

class _ReferralCard extends StatelessWidget {
  final Referral referral;
  final Child? child;
  const _ReferralCard({required this.referral, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = referral;
    final c = child;
    final days = DateTime.now().difference(r.date).inDays;
    return ClinicalCard(
      onTap: c == null ? null : () => ScreeningLauncher.detail(context, c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(c?.name ?? l.tr('unknownChild'), style: AppTextStyles.subheading1)),
              ReferralStatusPill(status: r.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(r.hospital.isEmpty ? l.tr('hospitalNotChosen') : r.hospital, style: AppTextStyles.bodyMedium),
          const SizedBox(height: 4),
          Text(
            l.tr('referredDaysAgo', {'date': DateFormat('d MMM yyyy').format(r.date), 'n': days}),
            style: AppTextStyles.bodySmall.copyWith(
              color: r.status == 'pending' && days > 14 ? AppColors.error : AppColors.textHint,
            ),
          ),
          if (r.outcome != null) ...[
            const SizedBox(height: 4),
            Text(
              '${l.tr('diagnosticResult')}: ${l.tr(referralOutcomeKey(r.outcome))}',
              style: AppTextStyles.bodySmall.copyWith(
                color: r.outcome == ReferralOutcome.hearingLoss ? AppColors.error : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => showReferralUpdateSheet(context, r),
                icon: const Icon(Icons.update_rounded, size: 18),
                label: Text(l.tr('updateStatus')),
              ),
              if (c != null && ContactActions.canContact(c.parentPhone)) ...[
                IconButton(
                  tooltip: l.tr('callParent'),
                  icon: const Icon(Icons.call_rounded, color: AppColors.primary),
                  onPressed: () => ContactActions.call(context, c.parentPhone),
                ),
                if (r.status == 'pending' || r.status == 'scheduled')
                  IconButton(
                    tooltip: l.tr('smsReminder'),
                    icon: const Icon(Icons.sms_outlined, color: AppColors.primary),
                    onPressed: () => sendReferralReminderSms(context, r, c),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
