import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/clinical/result_level.dart';
import '../../../core/clinical/risk_flags.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../shared/widgets/clinical_widgets.dart';

/// One child in a list: identity, current status, risk flags and next visit.
class ChildCard extends StatelessWidget {
  final Child child;
  final Followup? nextVisit;
  final VoidCallback? onTap;
  final bool showParent;

  /// ASHA worker lists: the programme assigned this baby to the worker, who
  /// did not register it (the family registered it, or the baby was moved
  /// from another worker). Shown as "Assigned to you".
  final bool assignedToMe;

  /// Parents: name the ASHA worker assigned to the baby, if any.
  final bool showAsha;

  const ChildCard({
    super.key,
    required this.child,
    this.nextVisit,
    this.onTap,
    this.showParent = false,
    this.assignedToMe = false,
    this.showAsha = false,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final level = ResultLevel.of(child.lastScreeningResult ?? child.status);
    final risks = riskFlagKeys(child);
    final date = DateFormat('d MMM yyyy');

    final subtitle = [
      ageLabel(l, child.dob),
      genderLabel(l, child.gender),
      if (child.village != null && child.village!.isNotEmpty) child.village!,
    ].join(' · ');

    return ClinicalCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChildAvatar(name: child.name, level: level),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name.isEmpty ? l.tr('unnamedChild') : child.name,
                      style: AppTextStyles.subheading1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(subtitle, style: AppTextStyles.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (showParent && child.parentName.isNotEmpty)
                      Text(
                        l.tr('parentOf', {'name': child.parentName}),
                        style: AppTextStyles.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (showAsha && (child.assignedAshaName ?? '').isNotEmpty)
                      Text(
                        l.tr('ashaWorkerLine', {'name': child.assignedAshaName!}),
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              StatusBadge(level: level),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          const Divider(height: AppSpacing.m),
          Row(
            children: [
              Icon(
                child.lastScreeningDate != null ? Icons.event_available_rounded : Icons.event_busy_rounded,
                size: 16,
                color: AppColors.textHint,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  child.lastScreeningDate != null
                      ? l.tr('lastScreenedOn', {
                          'date': date.format(child.lastScreeningDate!),
                          'type': screeningTypeLabel(l, child.lastScreeningType ?? 'q'),
                        })
                      : l.tr('notScreenedYet'),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          if (nextVisit != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.event_note_rounded,
                  size: 16,
                  color: nextVisit!.isOverdue ? AppColors.error : AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    nextVisit!.isOverdue
                        ? l.tr('visitOverdueSince', {'date': date.format(nextVisit!.visitDate)})
                        : l.tr('nextVisitOn', {'date': date.format(nextVisit!.visitDate)}),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: nextVisit!.isOverdue ? AppColors.error : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (risks.isNotEmpty || assignedToMe) ...[
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (assignedToMe) InfoChip(icon: Icons.assignment_ind_rounded, label: l.tr('assignedToYou')),
                ...risks.map((k) => RiskChip(label: l.tr(k))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Amber chip marking a birth-history risk factor.
class RiskChip extends StatelessWidget {
  final String label;
  const RiskChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarning,
        borderRadius: BorderRadius.circular(AppSpacing.radiusS),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.priority_high_rounded, size: 12, color: AppColors.warning),
          const SizedBox(width: 2),
          Text(label, style: AppTextStyles.caption.copyWith(color: AppColors.warning, fontSize: 11.5)),
        ],
      ),
    );
  }
}

/// Blue chip with neutral information about a child (e.g. who registered it).
class InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const InfoChip({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceInfo,
        borderRadius: BorderRadius.circular(AppSpacing.radiusS),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.info),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.caption.copyWith(color: AppColors.info, fontSize: 11.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
