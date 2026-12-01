import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/clinical/result_level.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/data/services/v2/app_firestore_service.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/records/screening_launcher.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';

/// The two-phase screening pathway for the active child:
///   1. Risk & behaviour questionnaire (everyone)
///   2. BOA test (when the questionnaire result is "refer", or to recheck)
///
/// Status comes from the child's saved screenings — not from a single
/// device-wide flag, which previously showed one child's result for all.
class ScreeningTabScreen extends StatelessWidget {
  const ScreeningTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final babies = context.watch<BabyProvider>();
    final child = babies.baby;

    return Scaffold(
      appBar: AppBar(title: Text(l.hearingScreening)),
      body: child == null
          ? Center(
              child: EmptyState(
                icon: Icons.child_care_rounded,
                title: l.tr('noChildrenTitle'),
                message: l.tr('addChildBody'),
                actionLabel: l.tr('addChildAction'),
                onAction: () => context.push(RouteConstants.babyProfile),
              ),
            )
          : _ChildPathway(key: ValueKey(child.childId), child: child, siblings: babies.babies),
    );
  }
}

class _ChildPathway extends StatefulWidget {
  final Child child;
  final List<Child> siblings;
  const _ChildPathway({super.key, required this.child, required this.siblings});

  @override
  State<_ChildPathway> createState() => _ChildPathwayState();
}

class _ChildPathwayState extends State<_ChildPathway> {
  late final Stream<List<Screening>> _stream =
      context.read<AppFirestoreService>().getScreeningsForChild(widget.child.childId);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final child = widget.child;
    return StreamBuilder<List<Screening>>(
      stream: _stream,
      builder: (context, snap) {
        final list = snap.data ?? const <Screening>[];
        Screening? lastQ;
        Screening? lastBoa;
        for (final s in list) {
          if (s.isQuestionnaire) lastQ ??= s;
          if (s.isBoa) lastBoa ??= s;
        }
        final qLevel = lastQ == null ? null : ResultLevel.of(lastQ.result);
        final boaLevel = lastBoa == null ? null : ResultLevel.of(lastBoa.result);
        final boaNeeded = qLevel == ResultLevel.refer || boaLevel == ResultLevel.monitor;

        return ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
          children: [
            if (widget.siblings.length > 1) ...[
              Wrap(
                spacing: AppSpacing.s,
                children: [
                  for (final c in widget.siblings)
                    ChoiceChip(
                      label: Text(c.name),
                      selected: c.childId == child.childId,
                      onSelected: (_) => context.read<BabyProvider>().selectChild(c.childId),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
            ],
            Text(l.tr('pathwayFor', {'name': child.name}), style: AppTextStyles.h3),
            const SizedBox(height: 4),
            Text(l.tr('pathwayIntro'), style: AppTextStyles.bodyMedium),
            const SizedBox(height: AppSpacing.l),
            _PhaseCard(
              number: 1,
              icon: Icons.assignment_rounded,
              title: l.tr('phase1Title'),
              description: l.tr('phase1Body'),
              duration: l.tr('phase1Duration'),
              level: qLevel,
              date: lastQ?.date,
              statusText: qLevel == null ? l.tr('statusToDo') : null,
              primaryLabel: lastQ == null ? l.tr('actionStartQuestionnaire') : l.tr('actionRepeatQuestionnaire'),
              onPrimary: () => ScreeningLauncher.questionnaire(context, child),
              secondaryLabel: lastQ == null ? null : l.tr('viewResult'),
              onSecondary: lastQ == null
                  ? null
                  : () => context.push(RouteConstants.screeningDetail, extra: {'screening': lastQ, 'child': child}),
            ),
            _Connector(active: lastQ != null),
            _PhaseCard(
              number: 2,
              icon: Icons.graphic_eq_rounded,
              title: l.tr('phase2Title'),
              description: l.tr('phase2Body'),
              duration: l.tr('phase2Duration'),
              level: boaLevel,
              date: lastBoa?.date,
              statusText: boaLevel != null
                  ? null
                  : (lastQ == null
                      ? l.tr('statusAfterPhase1')
                      : (boaNeeded ? l.tr('statusRequired') : l.tr('statusOptional'))),
              highlight: boaNeeded && boaLevel == null,
              primaryLabel: lastBoa == null ? l.tr('actionStartBoa') : l.tr('actionRepeatBoa'),
              onPrimary: lastQ == null ? null : () => ScreeningLauncher.boa(context, child),
              secondaryLabel: lastBoa == null ? null : l.tr('viewResult'),
              onSecondary: lastBoa == null
                  ? null
                  : () => context.push(RouteConstants.screeningDetail, extra: {'screening': lastBoa, 'child': child}),
            ),
            const SizedBox(height: AppSpacing.l),
            if (boaNeeded && boaLevel == null)
              NoticeBanner(
                level: NoticeLevel.warning,
                title: l.tr('boaNeededTitle'),
                message: l.tr('boaNeededBody'),
              )
            else if (boaLevel == ResultLevel.refer)
              NoticeBanner(
                level: NoticeLevel.error,
                title: l.tr('nextAudiologyTitle'),
                message: l.tr('nextAudiologyBody'),
                actionLabel: l.tr('actionViewReferral'),
                onAction: () => ScreeningLauncher.detail(context, child),
              ),
            const SizedBox(height: AppSpacing.l),
            ActionTile(
              icon: Icons.folder_shared_rounded,
              title: l.tr('toolRecords'),
              subtitle: l.tr('toolRecordsSub'),
              onTap: () => ScreeningLauncher.detail(context, child),
            ),
            const SizedBox(height: AppSpacing.xl),
            const ScreeningDisclaimer(),
          ],
        );
      },
    );
  }
}

class _PhaseCard extends StatelessWidget {
  final int number;
  final IconData icon;
  final String title;
  final String description;
  final String duration;
  final ResultLevel? level;
  final DateTime? date;
  final String? statusText;
  final bool highlight;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _PhaseCard({
    required this.number,
    required this.icon,
    required this.title,
    required this.description,
    required this.duration,
    required this.level,
    required this.date,
    required this.statusText,
    required this.primaryLabel,
    required this.onPrimary,
    this.highlight = false,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final enabled = onPrimary != null;
    return ClinicalCard(
      borderColor: highlight ? AppColors.warning : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: enabled ? AppColors.primaryLight : AppColors.surfaceVariant,
                child: Text('$number', style: AppTextStyles.subheading1.copyWith(color: enabled ? AppColors.primary : AppColors.textHint)),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.subheading1),
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 14, color: AppColors.textHint),
                        const SizedBox(width: 4),
                        Text(duration, style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
              if (level != null)
                StatusBadge(level: level!)
              else if (statusText != null)
                Text(
                  statusText!,
                  style: AppTextStyles.caption.copyWith(color: highlight ? AppColors.warning : AppColors.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Text(description, style: AppTextStyles.bodyMedium),
          if (date != null) ...[
            const SizedBox(height: AppSpacing.s),
            Text(l.tr('lastDoneOn', {'date': DateFormat('d MMM yyyy').format(date!)}), style: AppTextStyles.bodySmall),
          ],
          const SizedBox(height: AppSpacing.m),
          FilledButton.icon(
            onPressed: onPrimary,
            icon: Icon(icon),
            label: Text(primaryLabel),
          ),
          if (secondaryLabel != null && onSecondary != null)
            TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
        ],
      ),
    );
  }
}

class _Connector extends StatelessWidget {
  final bool active;
  const _Connector({required this.active});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 33),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(width: 2, height: 20, color: active ? AppColors.primary : AppColors.border),
      ),
    );
  }
}
