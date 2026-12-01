import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/clinical/ehdi_timeline.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/referral.dart';
import '../../../shared/widgets/clinical_widgets.dart';

/// Visual "1-3-6" EHDI timeline for one child.
class EhdiTimelineCard extends StatelessWidget {
  final Child child;
  final List<Referral> referrals;

  const EhdiTimelineCard({super.key, required this.child, this.referrals = const []});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final steps = EhdiTimeline.forChild(child, referrals: referrals);
    final titles = [l.tr('ehdiStep1'), l.tr('ehdiStep3'), l.tr('ehdiStep6')];

    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timeline_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.s),
              Expanded(child: Text(l.tr('ehdiTitle'), style: AppTextStyles.subheading1)),
            ],
          ),
          const SizedBox(height: 2),
          Text(l.tr('ehdiSubtitle'), style: AppTextStyles.bodySmall),
          const SizedBox(height: AppSpacing.m),
          for (var i = 0; i < steps.length; i++)
            _StepRow(
              step: steps[i],
              title: titles[i],
              isLast: i == steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final EhdiStep step;
  final String title;
  final bool isLast;

  const _StepRow({required this.step, required this.title, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (color, icon, stateKey) = switch (step.state) {
      EhdiState.done => (AppColors.success, Icons.check_circle_rounded, 'ehdiDone'),
      EhdiState.due => (AppColors.primary, Icons.radio_button_checked_rounded, 'ehdiDue'),
      EhdiState.overdue => (AppColors.error, Icons.error_rounded, 'ehdiOverdue'),
      EhdiState.waiting => (AppColors.textHint, Icons.hourglass_empty_rounded, 'ehdiWaiting'),
      EhdiState.notNeeded => (AppColors.textHint, Icons.remove_circle_outline_rounded, 'ehdiNotNeeded'),
    };
    final deadline = DateFormat('d MMM yyyy').format(step.deadline);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Icon(icon, color: color, size: 22),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: AppColors.divider, margin: const EdgeInsets.symmetric(vertical: 2)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600))),
                      Text(l.tr(stateKey), style: AppTextStyles.caption.copyWith(color: color)),
                    ],
                  ),
                  Text(
                    step.state == EhdiState.notNeeded
                        ? l.tr('ehdiNotNeededHint')
                        : l.tr('ehdiTargetBy', {'date': deadline}),
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
