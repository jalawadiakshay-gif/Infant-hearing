import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/boa/presentation/controllers/boa_controller.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';

/// Three-step BOA set-up: prepare the room, position the baby and phone,
/// and record the guardian's consent for the session video.
class BoaWizardScreen extends StatefulWidget {
  const BoaWizardScreen({super.key});

  @override
  State<BoaWizardScreen> createState() => _BoaWizardScreenState();
}

class _BoaWizardScreenState extends State<BoaWizardScreen> {
  int _step = 0;
  final Set<String> _prep = {};
  final Set<String> _position = {};
  bool _recordVideo = true;
  bool _consent = false;

  static const _prepKeys = ['wzQuiet', 'wzState', 'wzNoToys', 'wzStill', 'wzCharged'];
  static const _positionKeys = ['wzStand', 'wzFrame', 'wzLight', 'wzDistance'];

  bool get _canContinue => switch (_step) {
        0 => _prep.length == _prepKeys.length,
        1 => _position.length == _positionKeys.length,
        _ => !_recordVideo || _consent,
      };

  void _next() {
    if (_step < 2) {
      setState(() => _step++);
      return;
    }
    context.read<BoaController>().setVideoConsent(_recordVideo && _consent);
    context.pushReplacement(RouteConstants.boaTest);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final child = context.watch<BabyProvider>().baby;
    final titles = [l.tr('wzStep1'), l.tr('wzStep2'), l.tr('wzStep3')];

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.tr('wzTitle')),
          leading: IconButton(
            tooltip: l.tr('close'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: Column(
          children: [
            _Stepper(titles: titles, current: _step),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxl),
                children: [
                  if (child != null) ...[
                    Text(l.tr('testingFor', {'name': child.name}), style: AppTextStyles.bodySmall),
                    const SizedBox(height: AppSpacing.s),
                  ],
                  if (_step == 0) ..._prepStep(l),
                  if (_step == 1) ..._positionStep(l),
                  if (_step == 2) ..._consentStep(l),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
            child: Row(
              children: [
                if (_step > 0) ...[
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      onPressed: () => setState(() => _step--),
                      child: Text(l.back),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s),
                ],
                Expanded(
                  flex: 3,
                  child: ElevatedButton(
                    onPressed: _canContinue ? _next : null,
                    child: Text(_step == 2 ? l.tr('wzStartTest') : l.continueButton),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _prepStep(AppLocalizations l) => [
        Text(l.tr('wzStep1Title'), style: AppTextStyles.h2),
        const SizedBox(height: 4),
        Text(l.tr('wzStep1Body'), style: AppTextStyles.bodyMedium),
        const SizedBox(height: AppSpacing.l),
        for (final k in _prepKeys) ...[
          _CheckCard(
            title: l.tr(k),
            subtitle: l.tr('${k}Hint'),
            icon: switch (k) {
              'wzQuiet' => Icons.volume_off_rounded,
              'wzState' => Icons.child_care_rounded,
              'wzNoToys' => Icons.toys_outlined,
              'wzStill' => Icons.do_not_touch_outlined,
              _ => Icons.battery_charging_full_rounded,
            },
            checked: _prep.contains(k),
            onChanged: (v) => setState(() => v ? _prep.add(k) : _prep.remove(k)),
          ),
          const SizedBox(height: AppSpacing.s),
        ],
      ];

  List<Widget> _positionStep(AppLocalizations l) => [
        Text(l.tr('wzStep2Title'), style: AppTextStyles.h2),
        const SizedBox(height: 4),
        Text(l.tr('wzStep2Body'), style: AppTextStyles.bodyMedium),
        const SizedBox(height: AppSpacing.l),
        const _PositionDiagram(),
        const SizedBox(height: AppSpacing.l),
        for (final k in _positionKeys) ...[
          _CheckCard(
            title: l.tr(k),
            subtitle: l.tr('${k}Hint'),
            icon: switch (k) {
              'wzStand' => Icons.phone_android_rounded,
              'wzFrame' => Icons.crop_free_rounded,
              'wzLight' => Icons.wb_sunny_outlined,
              _ => Icons.straighten_rounded,
            },
            checked: _position.contains(k),
            onChanged: (v) => setState(() => v ? _position.add(k) : _position.remove(k)),
          ),
          const SizedBox(height: AppSpacing.s),
        ],
      ];

  List<Widget> _consentStep(AppLocalizations l) => [
        Text(l.tr('wzStep3Title'), style: AppTextStyles.h2),
        const SizedBox(height: 4),
        Text(l.tr('wzStep3Body'), style: AppTextStyles.bodyMedium),
        const SizedBox(height: AppSpacing.l),
        ClinicalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final k in ['consentPoint1', 'consentPoint2', 'consentPoint3', 'consentPoint4'])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.primary),
                      const SizedBox(width: AppSpacing.s),
                      Expanded(child: Text(l.tr(k), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        ClinicalCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                value: _recordVideo,
                onChanged: (v) => setState(() {
                  _recordVideo = v;
                  if (!v) _consent = false;
                }),
                title: Text(l.tr('recordVideoSwitch')),
                subtitle: Text(l.tr('recordVideoSwitchSub')),
              ),
              if (_recordVideo) ...[
                const Divider(height: 1),
                CheckboxListTile(
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(l.tr('consentCheckbox'), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
                ),
              ],
            ],
          ),
        ),
        if (!_recordVideo) ...[
          const SizedBox(height: AppSpacing.m),
          NoticeBanner(level: NoticeLevel.warning, message: l.tr('noVideoWarning')),
        ],
      ];
}

class _Stepper extends StatelessWidget {
  final List<String> titles;
  final int current;
  const _Stepper({required this.titles, required this.current});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
      child: Row(
        children: [
          for (var i = 0; i < titles.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  color: i <= current ? AppColors.primary : AppColors.border,
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: i < current
                      ? AppColors.success
                      : (i == current ? AppColors.primary : AppColors.border),
                  child: i < current
                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                      : Text('${i + 1}', style: AppTextStyles.caption.copyWith(color: Colors.white)),
                ),
                const SizedBox(height: 4),
                Text(
                  titles[i],
                  style: AppTextStyles.caption.copyWith(
                    color: i == current ? AppColors.primary : AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CheckCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool checked;
  final ValueChanged<bool> onChanged;

  const _CheckCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.checked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ClinicalCard(
      padding: EdgeInsets.zero,
      borderColor: checked ? AppColors.success.withValues(alpha: 0.6) : null,
      child: CheckboxListTile(
        value: checked,
        onChanged: (v) => onChanged(v ?? false),
        secondary: Icon(icon, color: checked ? AppColors.success : AppColors.primary),
        title: Text(title, style: AppTextStyles.subheading1.copyWith(fontSize: 15)),
        subtitle: Text(subtitle, style: AppTextStyles.bodySmall),
      ),
    );
  }
}

/// Simple drawing: phone on a stand, pointing at the baby lying on its back.
class _PositionDiagram extends StatelessWidget {
  const _PositionDiagram();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ClinicalCard(
      color: AppColors.primaryLight,
      borderColor: AppColors.primary.withValues(alpha: 0.2),
      child: Row(
        children: [
          Column(
            children: [
              const Icon(Icons.phone_android_rounded, size: 44, color: AppColors.primaryDark),
              Text(l.tr('diagramPhone'), style: AppTextStyles.caption),
            ],
          ),
          Expanded(
            child: Column(
              children: [
                Text(l.tr('diagramDistance'), style: AppTextStyles.caption.copyWith(color: AppColors.primaryDark)),
                Row(
                  children: [
                    Expanded(child: Container(height: 2, color: AppColors.primary)),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.primary),
                  ],
                ),
              ],
            ),
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.primary, width: 2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.child_friendly_rounded, size: 34, color: AppColors.primaryDark),
              ),
              Text(l.tr('diagramBaby'), style: AppTextStyles.caption),
            ],
          ),
        ],
      ),
    );
  }
}
