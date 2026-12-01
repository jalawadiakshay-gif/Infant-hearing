import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/hearing_milestones.dart';
import '../../../core/clinical/result_level.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../baby/providers/baby_provider.dart';
import '../../records/screening_launcher.dart';

/// Age-appropriate hearing & speech milestone check (parent self-check).
///
/// Late-onset or progressive hearing loss is missed by a single newborn
/// test, so parents are encouraged to re-check these at every age band.
class MilestoneCheckScreen extends StatefulWidget {
  final String? childId;
  const MilestoneCheckScreen({super.key, this.childId});

  @override
  State<MilestoneCheckScreen> createState() => _MilestoneCheckScreenState();
}

enum _Ans { yes, notYet, unsure }

class _MilestoneCheckScreenState extends State<MilestoneCheckScreen> {
  final Map<String, _Ans> _answers = {};
  bool _showPrevious = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final babies = context.watch<BabyProvider>();
    final Child? child = widget.childId != null ? babies.childById(widget.childId!) : babies.baby;

    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.tr('toolMilestones'))),
        body: Center(
          child: EmptyState(
            icon: Icons.child_care_rounded,
            title: l.tr('noChildrenTitle'),
            message: l.tr('addChildBody'),
          ),
        ),
      );
    }

    final band = HearingMilestones.bandFor(child.ageMonths);
    final previous = HearingMilestones.previous(band);
    final items = [
      ...band.itemKeys,
      if (_showPrevious && previous != null) ...previous.itemKeys,
    ];
    final answered = items.where(_answers.containsKey).length;
    final concerns = items.where((k) => _answers[k] == _Ans.notYet).length;
    final unsure = items.where((k) => _answers[k] == _Ans.unsure).length;
    final complete = answered == items.length;

    return Scaffold(
      appBar: AppBar(title: Text(l.tr('toolMilestones'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          ClinicalCard(
            child: Row(
              children: [
                ChildAvatar(name: child.name),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(child.name, style: AppTextStyles.subheading1),
                      Text('${ageLabel(l, child.dob)} · ${l.tr(band.titleKey)}', style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Text(l.tr('msIntro'), style: AppTextStyles.bodyMedium),
          const SizedBox(height: AppSpacing.l),
          SectionHeader(title: l.tr(band.titleKey)),
          for (final k in band.itemKeys) ...[
            _MilestoneItem(
              text: l.tr(k),
              value: _answers[k],
              onChanged: (v) => setState(() => _answers[k] = v),
            ),
            const SizedBox(height: AppSpacing.s),
          ],
          if (previous != null) ...[
            const SizedBox(height: AppSpacing.s),
            if (!_showPrevious)
              TextButton.icon(
                onPressed: () => setState(() => _showPrevious = true),
                icon: const Icon(Icons.history_rounded),
                label: Text(l.tr('msShowEarlier')),
              )
            else ...[
              SectionHeader(title: l.tr(previous.titleKey)),
              for (final k in previous.itemKeys) ...[
                _MilestoneItem(
                  text: l.tr(k),
                  value: _answers[k],
                  onChanged: (v) => setState(() => _answers[k] = v),
                ),
                const SizedBox(height: AppSpacing.s),
              ],
            ],
          ],
          const SizedBox(height: AppSpacing.l),
          if (!complete)
            NoticeBanner(message: l.tr('msAnswerAll', {'n': items.length - answered}))
          else if (concerns > 0)
            NoticeBanner(
              level: NoticeLevel.warning,
              title: l.tr('msConcernTitle'),
              message: l.tr('msConcernBody'),
              actionLabel: l.tr('actionStartQuestionnaire'),
              onAction: () => ScreeningLauncher.questionnaire(context, child),
            )
          else if (unsure > 0)
            NoticeBanner(
              title: l.tr('msUnsureTitle'),
              message: l.tr('msUnsureBody'),
            )
          else
            NoticeBanner(
              level: NoticeLevel.success,
              title: l.tr('msAllGoodTitle'),
              message: l.tr('msAllGoodBody'),
            ),
          const SizedBox(height: AppSpacing.l),
          NoticeBanner(
            level: NoticeLevel.error,
            icon: Icons.emergency_rounded,
            title: l.tr('msRedFlagsTitle'),
            message: l.tr('msRedFlagsBody'),
          ),
          const SizedBox(height: AppSpacing.l),
          const ScreeningDisclaimer(),
        ],
      ),
    );
  }
}

class _MilestoneItem extends StatelessWidget {
  final String text;
  final _Ans? value;
  final ValueChanged<_Ans> onChanged;

  const _MilestoneItem({required this.text, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Color? border;
    if (value == _Ans.notYet) border = AppColors.warning;
    if (value == _Ans.yes) border = AppColors.success.withValues(alpha: 0.5);
    return ClinicalCard(
      borderColor: border,
      padding: const EdgeInsets.all(AppSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: AppTextStyles.bodyLarge),
          const SizedBox(height: AppSpacing.s),
          SegmentedButton<_Ans>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _Ans.yes, label: Text(l.yes), icon: const Icon(Icons.check_rounded)),
              ButtonSegment(value: _Ans.notYet, label: Text(l.tr('msNotYet')), icon: const Icon(Icons.close_rounded)),
              ButtonSegment(value: _Ans.unsure, label: Text(l.tr('msUnsure'))),
            ],
            selected: value == null ? <_Ans>{} : {value!},
            onSelectionChanged: (s) {
              if (s.isNotEmpty) onChanged(s.first);
            },
          ),
        ],
      ),
    );
  }
}
