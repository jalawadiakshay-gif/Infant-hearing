import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';

/// Short, evidence-based awareness cards (tap → Learn screen).
class AwarenessCarousel extends StatelessWidget {
  const AwarenessCarousel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    final items = [
      (Icons.schedule_rounded, AppColors.primary, 'tipEarlyTitle', 'tipEarlyBody'),
      (Icons.warning_amber_rounded, AppColors.warning, 'tipRiskTitle', 'tipRiskBody'),
      (Icons.record_voice_over_rounded, AppColors.success, 'tipMilestoneTitle', 'tipMilestoneBody'),
      (Icons.hearing_rounded, AppColors.secondary, 'tipTestsTitle', 'tipTestsBody'),
      (Icons.volume_off_rounded, AppColors.error, 'tipNoiseTitle', 'tipNoiseBody'),
    ];

    return SizedBox(
      height: 170,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.m),
        itemBuilder: (context, i) {
          final (icon, color, title, body) = items[i];
          return _AwarenessCard(
            icon: icon,
            color: color,
            title: l.tr(title),
            body: l.tr(body),
            onTap: () => context.push(RouteConstants.medicalInsights),
          );
        },
      ),
    );
  }
}

class _AwarenessCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final VoidCallback onTap;

  const _AwarenessCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusL),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.s),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusS),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: AppSpacing.m),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.subheading1.copyWith(fontSize: 15),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.m),
                Expanded(
                  child: Text(
                    body,
                    style: AppTextStyles.bodyMedium,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
