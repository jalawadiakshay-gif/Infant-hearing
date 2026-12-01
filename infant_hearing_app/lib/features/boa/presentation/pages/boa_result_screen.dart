import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/parent/providers/parent_provider.dart';
import 'package:infant_hearing_app/shared/widgets/app_button.dart';
import 'package:infant_hearing_app/shared/widgets/app_card.dart';
import '../../domain/boa_models.dart';
import '../boa_texts.dart';
import '../controllers/boa_controller.dart';
import '../../services/boa_report_service.dart';
import 'package:infant_hearing_app/shared/widgets/report_type_dialog.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';
import 'package:infant_hearing_app/features/records/services/screening_report_archive.dart';

class BoaResultScreen extends StatelessWidget {
  const BoaResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BoaController>();
    final state = controller.state;
    final outcome = state.outcome;
    final l10n = AppLocalizations.of(context);

    final baby = context.read<BabyProvider>().baby;
    final parent = context.read<ParentProvider>().parent;

    if (outcome == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final resultColor = _outcomeColor(outcome);
    final resultIcon = _outcomeIcon(outcome);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.screeningResult),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            controller.reset();
            context.go(RouteConstants.mainLayout);
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _generatePDF(context, controller, baby, parent),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ResultHeroCard(
                outcome: outcome,
                label: _getOutcomeLabel(outcome, l10n),
                color: resultColor,
                icon: resultIcon,
                l10n: l10n,
              ),
              const SizedBox(height: AppSpacing.xl),

              _SectionLabel(l10n.tr('brInfant').toUpperCase()),
              const SizedBox(height: AppSpacing.s),
              AppCard(
                child: Column(
                  children: [
                    _InfoRow(label: l10n.tr('brName'), value: baby?.name ?? l10n.tr('brUnknown')),
                    _InfoRow(
                      label: l10n.tr('brAge'),
                      value: baby != null ? l10n.tr('ageMonthsN', {'n': baby.ageMonths}) : '—',
                    ),
                    _InfoRow(label: l10n.tr('brParent'), value: parent?.name ?? '—'),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              _SectionLabel(l10n.tr('brQuality').toUpperCase()),
              const SizedBox(height: AppSpacing.s),
              AppCard(
                child: Column(
                  children: [
                    _ReliabilityRow(
                      label: l10n.tr('brReliability'),
                      value: '${(state.testReliability * 100).toStringAsFixed(0)}%',
                      color: state.testReliability > 0.8 ? AppColors.success : AppColors.warning,
                    ),
                    const Divider(),
                    _InfoRow(label: l10n.tr('brNoise'), value: _avgNoise(state.trials, l10n)),
                    _InfoRow(
                      label: l10n.tr('brCatch'),
                      value: state.catchTrialCount == 0
                          ? l10n.tr('brCatchNone')
                          : l10n.tr('brCatchCorrect', {
                              'ok': state.catchTrialCount - state.falsePositiveCount,
                              'n': state.catchTrialCount,
                            }),
                    ),
                    _InfoRow(
                      label: l10n.tr('brAgreement'),
                      value: state.aiAgreement == null
                          ? l10n.tr('brNotAvailable')
                          : '${(state.aiAgreement! * 100).round()}%',
                    ),
                    _InfoRow(
                      label: l10n.tr('brVideo'),
                      value: state.localVideoPath != null
                          ? l10n.tr('brVideoSaved', {'t': _fmtDuration(state.videoDurationMs ?? 0)})
                          : l10n.tr(state.videoError != null ? 'brNotAvailable' : 'brNotRecorded'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              _SectionLabel(l10n.tr('brTrials').toUpperCase()),
              const SizedBox(height: AppSpacing.s),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _TrialsTable(trials: state.trials),
                    if (state.trials.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.l),
                        child: Text(l10n.tr('brNoTrials')),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              Text(
                l10n.tr('brAiNote'),
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: AppSpacing.xl),

              _SectionLabel(l10n.recommendedAction.toUpperCase()),
              const SizedBox(height: AppSpacing.s),
              AppCard(
                child: Text(
                  l10n.outcomeRecommendation(outcome),
                  style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold, color: resultColor),
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              AppCard(
                color: AppColors.surface,
                child: Text(
                  l10n.outcomeExplanation(outcome),
                  style: AppTextStyles.bodyMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              if (outcome == BoaOutcome.suspectedHearingLoss) ...[
                _ReferralCard(l10n: l10n),
                const SizedBox(height: AppSpacing.xl),
              ],

              const SizedBox(height: AppSpacing.xxxl),

              AppPrimaryButton(
                label: l10n.submit,
                icon: Icons.cloud_upload_outlined,
                onPressed: () async {
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => AlertDialog(
                      content: Row(
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(width: AppSpacing.m),
                          Expanded(child: Text(l10n.tr('btSaving'), style: AppTextStyles.bodyMedium)),
                        ],
                      ),
                    ),
                  );

                  BoaSubmitResult saveResult;
                  try {
                    final auth = context.read<AuthProvider>();
                    final archive = context.read<ScreeningReportArchive>();
                    saveResult = await controller.submitResult(
                      childId: baby?.childId ?? '',
                      // The signed-in user (parent or ASHA worker). Without it the
                      // follow-up / referral would not be created and the ASHA's
                      // statistics would miss this test.
                      conductedBy: FirebaseAuth.instance.currentUser?.uid ??
                          auth.currentUserProfile?.uid ??
                          '',
                      // The clinical PDF stored for the doctor, built from the saved record.
                      buildReport: (screening) => archive.buildPdf(screening, child: baby),
                    );
                  } catch (e) {
                    debugPrint('[BoaResult] save failed: $e');
                    saveResult = const BoaSubmitResult(saved: false, error: 'btSaveFailed');
                  }
                  if (!context.mounted) return;
                  Navigator.of(context).pop(); // dismiss progress dialog
                  final r = saveResult;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    backgroundColor: r.saved
                        ? (r.warning != null ? const Color(0xFFB45309) : AppColors.success)
                        : AppColors.error,
                    content: Text(l10n.tr(r.saved
                        ? (r.warning ?? r.info ?? 'btSaved')
                        : (r.error ?? 'btNotSaved'))),
                    duration: const Duration(seconds: 5),
                  ));
                  if (r.saved) {
                    await controller.reset();
                    if (context.mounted) context.go(RouteConstants.mainLayout);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.m),
              AppSecondaryButton(
                label: l10n.downloadReport,
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () => _generatePDF(context, controller, baby, parent),
              ),
              const SizedBox(height: AppSpacing.m),
              AppSecondaryButton(
                label: l10n.back,
                icon: Icons.home_outlined,
                onPressed: () {
                  controller.reset();
                  context.go(RouteConstants.mainLayout);
                },
              ),
              const SizedBox(height: AppSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _generatePDF(BuildContext context, BoaController controller, baby, parent) async {
    final isAsha = context.read<AshaProvider>().isLoggedIn;

    final selection = await ReportTypeSelectionDialog.show(context, isAshaDefault: isAsha);
    if (selection == null || !context.mounted) return; // User cancelled

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final reportService = BoaReportService();
      final l10n = AppLocalizations.of(context);
      final ageStr = baby?.ageMonths != null ? '${baby.ageMonths}' : 'N/A';
      await reportService.generateAndShareReport(
        reportType: selection == ReportSelectionType.clinical ? BoaReportType.clinical : BoaReportType.parent,
        babyName: baby?.name ?? 'Unknown',
        age: ageStr,
        // Same report number as the copy stored for the doctor.
        screeningId: reportNumber('boa', controller.sessionScreeningId),
        childCode: baby?.childCode as String?,
        outcome: controller.state.outcome!,
        trials: controller.state.trials,
        l10n: l10n,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).tr('brPdfError'))),
        );
      }
    } finally {
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  String _getOutcomeLabel(BoaOutcome outcome, AppLocalizations l10n) {
    switch (outcome) {
      case BoaOutcome.favorableHearingResponse: return l10n.boaFavorableResponse;
      case BoaOutcome.monitor: return l10n.boaMonitorResponse;
      case BoaOutcome.suspectedHearingLoss: return l10n.boaSuspectedLoss;
    }
  }

  Color _outcomeColor(BoaOutcome o) {
    switch (o) {
      case BoaOutcome.favorableHearingResponse: return AppColors.success;
      case BoaOutcome.monitor:                  return AppColors.warning;
      case BoaOutcome.suspectedHearingLoss:     return AppColors.error;
    }
  }

  IconData _outcomeIcon(BoaOutcome o) {
    switch (o) {
      case BoaOutcome.favorableHearingResponse: return Icons.check_circle_rounded;
      case BoaOutcome.monitor:                  return Icons.watch_later_rounded;
      case BoaOutcome.suspectedHearingLoss:     return Icons.warning_rounded;
    }
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
          Text(value, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _ReliabilityRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _ReliabilityRow({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
            child: Text(
              value,
              style: AppTextStyles.button.copyWith(color: color, fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrialsTable extends StatelessWidget {
  final List<BoaTrial> trials;
  const _TrialsTable({required this.trials});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final head = AppTextStyles.caption.copyWith(fontWeight: FontWeight.w800, color: AppColors.textSecondary);
    return Column(
      children: [
        Container(
          color: AppColors.surfaceVariant,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m, vertical: AppSpacing.s),
          child: Row(children: [
            SizedBox(width: 28, child: Text('#', style: head)),
            Expanded(flex: 2, child: Text(l.tr('stimulus'), style: head)),
            Expanded(flex: 3, child: Text(l.tr('brObserver'), style: head)),
            Expanded(flex: 3, child: Text(l.tr('brAiAnalysis'), style: head)),
          ]),
        ),
        ...trials.asMap().entries.map((entry) {
          final i = entry.key;
          final t = entry.value;
          final a = t.analysis;
          final agrees = t.aiAgrees;
          final obsColor = switch (t.response) {
            BoaResponse.responseDetected => AppColors.success,
            BoaResponse.noResponse => AppColors.error,
            BoaResponse.uncertain => const Color(0xFFB45309),
          };
          final aiText = a == null
              ? l.tr('brNotAvailable')
              : (a.verdict == BoaAiVerdict.response
                  ? '${l.responseType(a.responseType)}${a.latencyMs != null ? ' · ${a.latencyMs} ms' : ''}'
                  : l.aiVerdict(a.verdict));
          return Container(
            decoration: BoxDecoration(
              border: i == trials.length - 1
                  ? null
                  : const Border(bottom: BorderSide(color: AppColors.border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m, vertical: AppSpacing.m),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 28, child: Text('${i + 1}', style: AppTextStyles.bodySmall)),
                Expanded(
                  flex: 2,
                  child: Text(
                      t.isCatchTrial
                          ? l.tr('brSilent')
                          : (t.frequency == BoaFrequency.voice
                              ? '${t.dbLevel.label}\n${l.frequency(BoaFrequency.voice)}'
                              : t.dbLevel.label),
                      style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                      t.decidedBy == BoaDecider.app
                          ? '${l.observerResponse(t.response)} (${l.tr('btByApp')})'
                          : l.observerResponse(t.response),
                      style: AppTextStyles.bodySmall.copyWith(color: obsColor, fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  flex: 3,
                  child: Row(children: [
                    if (agrees != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(agrees ? Icons.check_rounded : Icons.compare_arrows_rounded,
                            size: 14, color: agrees ? AppColors.success : const Color(0xFFB45309)),
                      ),
                    Expanded(child: Text(aiText, style: AppTextStyles.bodySmall)),
                  ]),
                ),
              ]),
              if (a != null || t.videoOffsetMs != null) ...[
                const SizedBox(height: 6),
                Text(
                  [
                    if (a != null) l.aiWhy(a),
                    if (t.videoOffsetMs != null) l.tr('brVideoAt', {'t': _fmtDuration(t.videoOffsetMs!)}),
                    if (agrees == false) l.tr('brDisagree'),
                  ].join(' '),
                  style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ]),
          );
        }),
      ],
    );
  }
}

String _fmtDuration(int ms) {
  final s = ms ~/ 1000;
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

String _avgNoise(List<BoaTrial> trials, AppLocalizations l) {
  final v = trials.map((t) => t.noiseDb).where((n) => n > 0).toList();
  if (v.isEmpty) return l.tr('brNotMeasured');
  return '≈${(v.reduce((a, b) => a + b) / v.length).round()} dB SPL';
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTextStyles.caption.copyWith(
        fontWeight: FontWeight.bold,
        color: AppColors.primary,
        letterSpacing: 1.0,
      ),
    );
  }
}

class _ResultHeroCard extends StatelessWidget {
  final BoaOutcome outcome;
  final String label;
  final Color color;
  final IconData icon;
  final AppLocalizations l10n;

  const _ResultHeroCard({
    required this.outcome,
    required this.label,
    required this.color,
    required this.icon,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: color.withValues(alpha: 0.04),
      borderRadius: AppSpacing.radiusXL,
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 44),
          ),
          const SizedBox(height: AppSpacing.l),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: AppSpacing.s),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppSpacing.radiusXL),
            ),
            child: Text(
              label,
              style: AppTextStyles.button.copyWith(color: Colors.white, fontSize: 15),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(
            l10n.sectionComplete,
            style: AppTextStyles.subheading2,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ReferralCard extends StatelessWidget {
  final AppLocalizations l10n;
  const _ReferralCard({required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.l),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppSpacing.radiusL),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_hospital_outlined, color: AppColors.error, size: 20),
              const SizedBox(width: AppSpacing.s),
              Text(l10n.outcomeRefer, style: AppTextStyles.subheading1.copyWith(color: AppColors.error)),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Text(
            l10n.referralNote,
            style: AppTextStyles.bodyMedium,
          ),
        ],
      ),
    );
  }
}
