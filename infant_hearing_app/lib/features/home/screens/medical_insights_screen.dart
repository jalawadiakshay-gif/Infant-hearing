import 'package:flutter/material.dart';

import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';

/// Plain-language health education for families and ASHA workers.
class MedicalInsightsScreen extends StatelessWidget {
  const MedicalInsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    const topics = [
      _Topic(Icons.schedule_rounded, AppColors.primary, 'learnEhdiTitle', ['learnEhdi1', 'learnEhdi2', 'learnEhdi3']),
      _Topic(Icons.hearing_disabled_rounded, AppColors.error, 'learnSignsTitle',
          ['learnSigns1', 'learnSigns2', 'learnSigns3', 'learnSigns4', 'learnSigns5']),
      _Topic(Icons.warning_amber_rounded, AppColors.warning, 'learnRiskTitle',
          ['learnRisk1', 'learnRisk2', 'learnRisk3', 'learnRisk4', 'learnRisk5', 'learnRisk6']),
      _Topic(Icons.biotech_rounded, AppColors.secondary, 'learnTestsTitle', ['learnTests1', 'learnTests2', 'learnTests3']),
      _Topic(Icons.local_hospital_rounded, AppColors.primary, 'learnReferTitle', ['learnRefer1', 'learnRefer2', 'learnRefer3', 'learnRefer4']),
      _Topic(Icons.shield_rounded, AppColors.success, 'learnProtectTitle',
          ['learnProtect1', 'learnProtect2', 'learnProtect3', 'learnProtect4']),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l.tr('toolLearn'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          ClinicalCard(
            color: AppColors.primaryLight,
            borderColor: AppColors.primary.withValues(alpha: 0.2),
            child: Row(
              children: [
                const Icon(Icons.lightbulb_rounded, color: AppColors.primary, size: 32),
                const SizedBox(width: AppSpacing.m),
                Expanded(child: Text(l.tr('learnHero'), style: AppTextStyles.bodyLarge)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          for (var i = 0; i < topics.length; i++) ...[
            _TopicCard(topic: topics[i], initiallyExpanded: i == 0),
            const SizedBox(height: AppSpacing.s),
          ],
          const SizedBox(height: AppSpacing.l),
          NoticeBanner(
            icon: Icons.support_agent_rounded,
            title: l.tr('learnHelpTitle'),
            message: l.tr('learnHelpBody'),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(l.tr('learnSources'), style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}

class _Topic {
  final IconData icon;
  final Color color;
  final String titleKey;
  final List<String> pointKeys;
  const _Topic(this.icon, this.color, this.titleKey, this.pointKeys);
}

class _TopicCard extends StatelessWidget {
  final _Topic topic;
  final bool initiallyExpanded;
  const _TopicCard({required this.topic, this.initiallyExpanded = false});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ClinicalCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(AppSpacing.l, 0, AppSpacing.l, AppSpacing.l),
          leading: Container(
            padding: const EdgeInsets.all(AppSpacing.s),
            decoration: BoxDecoration(
              color: topic.color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppSpacing.radiusS),
            ),
            child: Icon(topic.icon, color: topic.color),
          ),
          title: Text(l.tr(topic.titleKey), style: AppTextStyles.subheading1),
          children: [
            for (final k in topic.pointKeys)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Icon(Icons.circle, size: 7, color: topic.color),
                    ),
                    const SizedBox(width: AppSpacing.m),
                    Expanded(child: Text(l.tr(k), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
