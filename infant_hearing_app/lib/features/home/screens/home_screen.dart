import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/features/auth/widgets/account_setup_banner.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/care/providers/care_provider.dart';
import 'package:infant_hearing_app/features/home/widgets/awareness_carousel.dart';
import 'package:infant_hearing_app/features/parent/providers/parent_provider.dart';
import 'package:infant_hearing_app/features/records/screening_launcher.dart';
import 'package:infant_hearing_app/features/records/widgets/child_card.dart';
import 'package:infant_hearing_app/features/records/widgets/ehdi_timeline_card.dart';
import 'package:infant_hearing_app/features/records/widgets/next_step_card.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';
import 'package:infant_hearing_app/shared/widgets/language_switcher.dart';

/// Parent / caregiver home: the active child, what to do next, and help.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final parent = context.watch<ParentProvider>().parent;
    final babies = context.watch<BabyProvider>();
    final care = context.watch<CareProvider>();
    final child = babies.baby;

    Followup? nextVisit;
    if (child != null) {
      for (final f in care.openFollowups) {
        if (f.childId == child.childId) {
          nextVisit = f;
          break;
        }
      }
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 72,
            titleSpacing: AppSpacing.l,
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusS),
                  child: Image.asset('assets/images/app_logo.png', width: 40, height: 40),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting(l), style: AppTextStyles.bodySmall),
                      Text(
                        parent?.name.isNotEmpty == true ? parent!.name : l.appName,
                        style: AppTextStyles.h3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: const [LanguagePopupButton(), SizedBox(width: AppSpacing.s)],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.xxxl),
            sliver: SliverList.list(
              children: [
                const AccountSetupBanner(),
                if (babies.babies.length > 1) ...[
                  _ChildSwitcher(children: babies.babies, selectedId: child?.childId),
                  const SizedBox(height: AppSpacing.m),
                ],
                if (child == null)
                  _AddChildCard(loading: !babies.isLoaded && !babies.loadTimedOut)
                else ...[
                  ChildCard(
                    child: child,
                    nextVisit: nextVisit,
                    showAsha: true,
                    onTap: () => ScreeningLauncher.detail(context, child),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  NextStepCard(child: child, nextVisit: nextVisit),
                  const SizedBox(height: AppSpacing.m),
                  EhdiTimelineCard(
                    child: child,
                    referrals: care.referrals.where((r) => r.childId == child.childId).toList(),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(title: l.tr('homeToolsTitle')),
                _QuickActions(child: child),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(title: l.tr('homeLearnTitle')),
              ],
            ),
          ),
          const SliverToBoxAdapter(child: AwarenessCarousel()),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.xl, AppSpacing.l, AppSpacing.xxxl),
              child: ScreeningDisclaimer(),
            ),
          ),
        ],
      ),
    );
  }

  String _greeting(AppLocalizations l) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l.goodMorning;
    if (hour < 17) return l.goodAfternoon;
    return l.goodEvening;
  }
}

class _ChildSwitcher extends StatelessWidget {
  final List<Child> children;
  final String? selectedId;
  const _ChildSwitcher({required this.children, required this.selectedId});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.s),
        itemBuilder: (context, i) {
          final c = children[i];
          final selected = c.childId == selectedId;
          return ChoiceChip(
            label: Text(c.name),
            selected: selected,
            avatar: Icon(Icons.child_care_rounded, size: 18, color: selected ? AppColors.primary : AppColors.textHint),
            onSelected: (_) => context.read<BabyProvider>().selectChild(c.childId),
          );
        },
      ),
    );
  }
}

class _AddChildCard extends StatelessWidget {
  final bool loading;
  const _AddChildCard({required this.loading});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (loading) {
      return ClinicalCard(
        child: Row(
          children: [
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: AppSpacing.m),
            Expanded(child: Text(l.tr('loadingRecords'), style: AppTextStyles.bodyMedium)),
          ],
        ),
      );
    }
    return ClinicalCard(
      color: AppColors.primaryLight,
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.child_friendly_rounded, color: AppColors.primary, size: 32),
          const SizedBox(height: AppSpacing.s),
          Text(l.tr('addChildTitle'), style: AppTextStyles.h3),
          const SizedBox(height: 4),
          Text(l.tr('addChildBody'), style: AppTextStyles.bodyMedium),
          const SizedBox(height: AppSpacing.m),
          FilledButton.icon(
            onPressed: () => context.push(RouteConstants.babyProfile),
            icon: const Icon(Icons.add_rounded),
            label: Text(l.tr('addChildAction')),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  final Child? child;
  const _QuickActions({required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = child;
    final tiles = <Widget>[
      ActionTile(
        icon: Icons.checklist_rounded,
        title: l.tr('toolMilestones'),
        subtitle: l.tr('toolMilestonesSub'),
        color: AppColors.secondary,
        onTap: c == null ? null : () => ScreeningLauncher.milestones(context, c),
      ),
      ActionTile(
        icon: Icons.folder_shared_rounded,
        title: l.tr('toolRecords'),
        subtitle: l.tr('toolRecordsSub'),
        onTap: c == null ? null : () => ScreeningLauncher.detail(context, c),
      ),
      ActionTile(
        icon: Icons.menu_book_rounded,
        title: l.tr('toolLearn'),
        subtitle: l.tr('toolLearnSub'),
        color: AppColors.success,
        onTap: () => context.push(RouteConstants.medicalInsights),
      ),
      ActionTile(
        icon: Icons.support_agent_rounded,
        title: l.tr('toolAssistant'),
        subtitle: l.tr('toolAssistantSub'),
        color: AppColors.accent,
        onTap: () => context.push(RouteConstants.chatbot),
      ),
    ];
    return Column(
      children: [
        for (final t in tiles) ...[t, const SizedBox(height: AppSpacing.s)],
      ],
    );
  }
}
