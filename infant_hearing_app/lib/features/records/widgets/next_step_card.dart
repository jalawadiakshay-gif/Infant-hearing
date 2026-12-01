import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/clinical/next_step.dart';
import '../../../core/clinical/result_level.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../screening_launcher.dart';

/// The single most important action for a child, in plain language.
class NextStepCard extends StatelessWidget {
  final Child child;
  final Followup? nextVisit;

  /// Overrides the default action (e.g. on the child record the referral
  /// section is already on screen).
  final VoidCallback? onAction;

  const NextStepCard({super.key, required this.child, this.nextVisit, this.onAction});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final step = NextStep.forChild(child, openFollowup: nextVisit);
    final tone = step.tone.color;
    final due = step.due;
    final overdue = due != null && nextVisit != null && nextVisit!.isOverdue;

    return ClinicalCard(
      color: step.tone.surface,
      borderColor: tone.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(step.icon, color: tone),
              const SizedBox(width: AppSpacing.s),
              Text(l.tr('nextStepLabel').toUpperCase(), style: AppTextStyles.overline.copyWith(color: tone)),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Text(l.tr(step.titleKey), style: AppTextStyles.h3),
          const SizedBox(height: 4),
          Text(l.tr(step.bodyKey), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
          if (due != null) ...[
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Icon(overdue ? Icons.error_rounded : Icons.event_rounded, size: 16, color: overdue ? AppColors.error : tone),
                const SizedBox(width: 6),
                Text(
                  overdue
                      ? l.tr('visitOverdueSince', {'date': DateFormat('d MMM yyyy').format(due)})
                      : l.tr('dueOn', {'date': DateFormat('d MMM yyyy').format(due)}),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: overdue ? AppColors.error : tone,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: switch (step.tone) {
                  ResultLevel.refer => AppColors.error,
                  ResultLevel.monitor => AppColors.warning,
                  _ => AppColors.primary,
                },
              ),
              onPressed: onAction ?? () => ScreeningLauncher.forNextStep(context, child, step),
              child: Text(l.tr(step.actionKey)),
            ),
          ),
        ],
      ),
    );
  }
}
