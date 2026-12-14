import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/result_level.dart';
import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/navigation_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../baby/providers/baby_provider.dart';
import '../../care/providers/care_provider.dart';
import '../../records/screening_launcher.dart';
import '../../records/widgets/child_card.dart';
import '../providers/asha_provider.dart';
import '../widgets/sync_status_card.dart';
import 'asha_alerts_screen.dart';

/// ASHA worker home: today's work list, programme numbers, quick actions
/// and the infants that need attention first.
class AshaDashboardScreen extends StatelessWidget {
  const AshaDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final asha = context.watch<AshaProvider>().asha;
    final babies = context.watch<BabyProvider>();
    final care = context.watch<CareProvider>();
    final nav = context.read<NavigationProvider>();
    final children = babies.babies;

    int count(ResultLevel lv) =>
        children.where((c) => ResultLevel.of(c.lastScreeningResult ?? c.status) == lv).length;
    final screened = children.where((c) => c.lastScreeningDate != null).length;

    final nextVisit = <String, Followup>{};
    for (final f in care.openFollowups) {
      nextVisit.putIfAbsent(f.childId, () => f);
    }

    // Needs attention: referred / monitor first, then infants over 1 month
    // who were never screened (EHDI 1-month goal missed).
    final attention = children.where((c) {
      final lv = ResultLevel.of(c.lastScreeningResult ?? c.status);
      if (lv == ResultLevel.refer || lv == ResultLevel.monitor) return true;
      return c.lastScreeningDate == null && c.ageMonths >= 1;
    }).toList()
      ..sort((a, b) => ResultLevel.of(a.lastScreeningResult ?? a.status)
          .priority
          .compareTo(ResultLevel.of(b.lastScreeningResult ?? b.status).priority));

    // Group villages case-insensitively ("Rampur" == "rampur").
    final villages = <String, int>{};
    final villageNames = <String, String>{};
    for (final c in children) {
      final v = (c.village ?? '').trim();
      if (v.isEmpty) continue;
      final key = v.toLowerCase();
      villageNames.putIfAbsent(key, () => v);
      villages[key] = (villages[key] ?? 0) + 1;
    }
    final alertCount = AshaAlertsScreen.countFor(babies, care);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 72,
            titleSpacing: AppSpacing.l,
            title: Row(
              children: [
                ChildAvatar(name: asha?.name ?? 'A', size: 42),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.tr('ashaGreeting'), style: AppTextStyles.bodySmall),
                      Text(asha?.name ?? '', style: AppTextStyles.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: l.tr('alertsTitle'),
                onPressed: () => context.push(RouteConstants.ashaNotifications),
                icon: Badge(
                  isLabelVisible: alertCount > 0,
                  label: Text('$alertCount'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
              const LanguagePopupButton(),
              const SizedBox(width: AppSpacing.s),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.xxxl),
            sliver: SliverList.list(
              children: [
                if (asha != null) _IdStrip(ashaId: asha.ashaId, phc: asha.phc, village: asha.village, district: asha.district),
                const SizedBox(height: AppSpacing.m),
                const SyncStatusCard(),
                const SizedBox(height: AppSpacing.m),
                _TodayCard(
                  overdue: care.overdue.length,
                  today: care.dueToday.length,
                  week: care.upcoming().length - care.dueToday.length,
                  referrals: care.openReferrals.where((r) => r.isPending).length,
                  onOpen: () => nav.setIndex(2),
                ),
                const SizedBox(height: AppSpacing.l),
                SectionHeader(title: l.tr('programmeNumbers')),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppSpacing.s,
                  crossAxisSpacing: AppSpacing.s,
                  childAspectRatio: 1.9,
                  children: [
                    MetricTile(
                      label: l.tr('metricRegistered'),
                      value: '${children.length}',
                      icon: Icons.child_care_rounded,
                      onTap: () => nav.setIndex(1),
                    ),
                    MetricTile(
                      label: l.tr('metricScreened'),
                      value: '$screened',
                      icon: Icons.fact_check_rounded,
                      color: AppColors.secondary,
                      onTap: () => nav.setIndex(1),
                    ),
                    MetricTile(
                      label: l.tr('metricMonitor'),
                      value: '${count(ResultLevel.monitor)}',
                      icon: ResultLevel.monitor.icon,
                      color: AppColors.warning,
                      onTap: () => nav.setIndex(1),
                    ),
                    MetricTile(
                      label: l.tr('metricReferred'),
                      value: '${count(ResultLevel.refer)}',
                      icon: ResultLevel.refer.icon,
                      color: AppColors.error,
                      onTap: () => nav.setIndex(2),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.l),
                SectionHeader(title: l.tr('quickActions')),
                ActionTile(
                  icon: Icons.person_add_alt_1_rounded,
                  title: l.tr('registerBaby'),
                  subtitle: l.tr('registerBabySub'),
                  onTap: () => context.push(RouteConstants.babyProfile),
                ),
                const SizedBox(height: AppSpacing.s),
                ActionTile(
                  icon: Icons.groups_rounded,
                  title: l.tr('campRegistration'),
                  subtitle: l.tr('campRegistrationSub'),
                  color: AppColors.secondary,
                  onTap: () => context.push(RouteConstants.ashaBatchRegistration),
                ),
                const SizedBox(height: AppSpacing.s),
                ActionTile(
                  icon: Icons.assignment_turned_in_rounded,
                  title: l.tr('myScreenings'),
                  subtitle: l.tr('myScreeningsSub'),
                  color: AppColors.primary,
                  onTap: () => context.push(RouteConstants.ashaScreeningHistory),
                ),
                const SizedBox(height: AppSpacing.s),
                ActionTile(
                  icon: Icons.insert_chart_outlined_rounded,
                  title: l.tr('monthlyReport'),
                  subtitle: l.tr('monthlyReportSub'),
                  color: AppColors.accent,
                  onTap: () => context.push(RouteConstants.ashaAshaReport),
                ),
                const SizedBox(height: AppSpacing.s),
                ActionTile(
                  icon: Icons.menu_book_rounded,
                  title: l.tr('toolLearn'),
                  subtitle: l.tr('toolLearnSubAsha'),
                  color: AppColors.success,
                  onTap: () => context.push(RouteConstants.medicalInsights),
                ),
                const SizedBox(height: AppSpacing.l),
                SectionHeader(
                  title: l.tr('needsAttention'),
                  actionLabel: attention.length > 5 ? l.tr('viewAll') : null,
                  onAction: () => nav.setIndex(1),
                ),
                if (!babies.isLoaded && !babies.loadTimedOut && children.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.l),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (children.isEmpty)
                  NoticeBanner(
                    message: l.tr('ashaNoChildren'),
                    actionLabel: l.tr('registerBaby'),
                    onAction: () => context.push(RouteConstants.babyProfile),
                  )
                else if (attention.isEmpty)
                  NoticeBanner(level: NoticeLevel.success, message: l.tr('nothingNeedsAttention'))
                else
                  for (final Child c in attention.take(5)) ...[
                    ChildCard(
                      child: c,
                      nextVisit: nextVisit[c.childId],
                      showParent: true,
                      assignedToMe: asha != null && c.isAssignedTo(asha.uid),
                      onTap: () => ScreeningLauncher.detail(context, c),
                    ),
                    const SizedBox(height: AppSpacing.s),
                  ],
                if (villages.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.l),
                  SectionHeader(title: l.tr('myVillages')),
                  Wrap(
                    spacing: AppSpacing.s,
                    runSpacing: AppSpacing.s,
                    children: [
                      for (final e in villages.entries)
                        ActionChip(
                          avatar: const Icon(Icons.location_on_outlined, size: 18),
                          label: Text('${villageNames[e.key]} (${e.value})'),
                          onPressed: () => context.push(RouteConstants.ashaVillage, extra: {'village': villageNames[e.key]}),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                const ScreeningDisclaimer(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IdStrip extends StatelessWidget {
  final String? ashaId;
  final String? phc;
  final String? village;
  final String? district;
  const _IdStrip({this.ashaId, this.phc, this.village, this.district});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final parts = [
      if ((ashaId ?? '').isNotEmpty) '${l.tr('ashaIdLabel')}: $ashaId',
      if ((phc ?? '').isNotEmpty) phc!,
      if ((village ?? '').isNotEmpty) village!,
      if ((district ?? '').isNotEmpty) district!,
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        const Icon(Icons.badge_outlined, size: 16, color: AppColors.textHint),
        const SizedBox(width: 6),
        Expanded(child: Text(parts.join(' · '), style: AppTextStyles.bodySmall)),
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  final int overdue;
  final int today;
  final int week;
  final int referrals;
  final VoidCallback onOpen;

  const _TodayCard({
    required this.overdue,
    required this.today,
    required this.week,
    required this.referrals,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget stat(String label, int n, Color color) => Expanded(
          child: Column(
            children: [
              Text('$n', style: AppTextStyles.h2.copyWith(color: n > 0 ? color : AppColors.textHint)),
              Text(label, textAlign: TextAlign.center, style: AppTextStyles.bodySmall),
            ],
          ),
        );
    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.today_rounded, color: AppColors.primary),
              const SizedBox(width: AppSpacing.s),
              Expanded(child: Text(l.tr('todaysWork'), style: AppTextStyles.subheading1)),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              stat(l.tr('groupOverdue'), overdue, AppColors.error),
              stat(l.tr('groupToday'), today, AppColors.warning),
              stat(l.tr('groupThisWeek'), week < 0 ? 0 : week, AppColors.primary),
              stat(l.tr('pendingReferrals'), referrals, AppColors.error),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          FilledButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.event_note_rounded),
            label: Text(l.tr('openWorkList')),
          ),
        ],
      ),
    );
  }
}
