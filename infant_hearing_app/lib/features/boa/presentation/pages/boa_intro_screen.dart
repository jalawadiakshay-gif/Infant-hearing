import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/clinical/result_level.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';
import 'package:infant_hearing_app/shared/widgets/language_switcher.dart';

/// What the BOA test is, what will happen, and who it is for.
class BoaIntroScreen extends StatelessWidget {
  const BoaIntroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final child = context.watch<BabyProvider>().baby;

    final steps = [
      (Icons.checklist_rounded, 'boaIntroStep1'),
      (Icons.hearing_rounded, 'boaIntroStep2'),
      (Icons.touch_app_rounded, 'boaIntroStep3'),
      (Icons.assignment_turned_in_rounded, 'boaIntroStep4'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l.tr('typeBoa')),
        actions: const [LanguagePopupButton(), SizedBox(width: AppSpacing.s)],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
          child: ElevatedButton.icon(
            onPressed: child == null ? null : () => context.push(RouteConstants.boaWizard),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(l.tr('boaStartSetup')),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxl),
        children: [
          if (child != null)
            ClinicalCard(
              child: Row(
                children: [
                  ChildAvatar(name: child.name, level: ResultLevel.of(child.lastScreeningResult ?? child.status)),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.tr('testingFor', {'name': child.name}), style: AppTextStyles.subheading1),
                        Text('${ageLabel(l, child.dob)} · ${genderLabel(l, child.gender)}', style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            NoticeBanner(level: NoticeLevel.warning, message: l.tr('selectChildFirst')),
          const SizedBox(height: AppSpacing.l),
          Text(l.tr('boaIntroTitle'), style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.s),
          Text(l.tr('boaIntroBody'), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
          const SizedBox(height: AppSpacing.l),
          SectionHeader(title: l.tr('whatWillHappen')),
          ClinicalCard(
            child: Column(
              children: [
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : AppSpacing.m),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.primaryLight,
                          child: Icon(steps[i].$1, size: 18, color: AppColors.primary),
                        ),
                        const SizedBox(width: AppSpacing.m),
                        Expanded(
                          child: Text(l.tr(steps[i].$2), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Row(
            children: [
              Expanded(child: _Fact(icon: Icons.timer_outlined, label: l.tr('boaFactTime'))),
              const SizedBox(width: AppSpacing.s),
              Expanded(child: _Fact(icon: Icons.volume_up_outlined, label: l.tr('boaFactLevels'))),
              const SizedBox(width: AppSpacing.s),
              Expanded(child: _Fact(icon: Icons.videocam_outlined, label: l.tr('boaFactVideo'))),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          NoticeBanner(
            icon: Icons.auto_awesome_rounded,
            title: l.tr('boaAiTitle'),
            message: l.tr('boaAiBody'),
          ),
          const SizedBox(height: AppSpacing.l),
          const ScreeningDisclaimer(),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Fact({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return ClinicalCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s, vertical: AppSpacing.m),
      child: Column(
        children: [
          Icon(icon, color: AppColors.secondary),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}
