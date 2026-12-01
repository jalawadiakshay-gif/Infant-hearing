import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/result_level.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/screening.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../questionnaire/models/questionnaire_models.dart';
import '../services/screening_report_archive.dart';

/// Read-only review of one saved screening (questionnaire or BOA).
class ScreeningDetailScreen extends StatelessWidget {
  final Screening screening;
  final Child? child;

  const ScreeningDetailScreen({super.key, required this.screening, this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = screening;
    final level = ResultLevel.of(s.result);

    return Scaffold(
      appBar: AppBar(title: Text(screeningTypeLabel(l, s.type))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          ClinicalCard(
            color: level.surface,
            borderColor: level.color.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(level.icon, color: level.color, size: 32),
                    const SizedBox(width: AppSpacing.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(level.label(l), style: AppTextStyles.h2.copyWith(color: level.color)),
                          Text(
                            [
                              if (child != null) child!.name,
                              DateFormat('d MMM yyyy, h:mm a').format(s.date),
                            ].join(' · '),
                            style: AppTextStyles.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.m),
                Text(level.meaning(l), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          if (s.isQuestionnaire) _QuestionnaireDetails(screening: s) else _BoaDetails(screening: s),
          const SizedBox(height: AppSpacing.l),
          if (s.pdfUrl != null)
            OutlinedButton.icon(
              onPressed: () => _openPdf(context, s.pdfUrl!),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: Text(l.tr('openReport')),
            ),
          if (s.isOffline || (s.isBoa && s.videoUrl == null && (s.boaVideoDurationMs ?? 0) > 0)) ...[
            const SizedBox(height: AppSpacing.m),
            NoticeBanner(message: l.tr('mediaPendingUpload')),
          ],
          const SizedBox(height: AppSpacing.l),
          const ScreeningDisclaimer(),
        ],
      ),
    );
  }

  Future<void> _openPdf(BuildContext context, String url) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(l.tr('preparingPdf'))));
    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      await Printing.layoutPdf(onLayout: (_) async => res.bodyBytes, name: 'Baalshravya_report.pdf');
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.tr('pdfOpenFailed')), backgroundColor: AppColors.error));
    }
  }
}

class _QuestionnaireDetails extends StatelessWidget {
  final Screening screening;
  const _QuestionnaireDetails({required this.screening});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = context.watch<LanguageProvider>().languageCode;
    final s = screening;
    final answers = s.qAnswers ?? const <String, String>{};
    // The questions as they were answered (older records may contain
    // questions that have since been replaced) — same as the PDF report.
    final parsed = ScreeningReportArchive.answersFromRecord(s);
    final sections = ScreeningReportArchive.sectionsForRecord(s.qAgeMonths ?? 0, parsed);

    final concerns = <(String, String)>[];
    for (final sec in sections) {
      for (final q in sec.questions) {
        final a = parsed[q.id];
        if (a == null || !q.scored) continue;
        if (q.riskScoreFor(a) > 0) concerns.add((q.localizedText(lang), a.localizedLabel(l)));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l.tr('summary')),
        ClinicalCard(
          child: Column(
            children: [
              InfoRow(label: l.tr('riskScore'), value: '${(s.qRiskPct ?? 0).toStringAsFixed(0)}%'),
              InfoRow(label: l.tr('ageAtScreening'), value: l.tr('ageMonthsN', {'n': s.qAgeMonths ?? '-'})),
              InfoRow(label: l.tr('questionsAnswered'), value: '${answers.length}'),
              const SizedBox(height: AppSpacing.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ((s.qRiskPct ?? 0) / 100).clamp(0.0, 1.0),
                  minHeight: 8,
                  color: ResultLevel.of(s.result).color,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('0–30% ${l.tr('statusPass')}', style: AppTextStyles.bodySmall),
                  Text('31–60% ${l.tr('statusMonitor')}', style: AppTextStyles.bodySmall),
                  Text('>60% ${l.tr('statusRefer')}', style: AppTextStyles.bodySmall),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.l),
        SectionHeader(title: l.tr('answersOfConcern', {'n': concerns.length})),
        if (concerns.isEmpty)
          ClinicalCard(child: Text(l.tr('noConcernAnswers'), style: AppTextStyles.bodyMedium))
        else
          ClinicalCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < concerns.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                  ListTile(
                    leading: const Icon(Icons.flag_rounded, color: AppColors.warning),
                    title: Text(concerns[i].$1, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
                    trailing: Text(concerns[i].$2, style: AppTextStyles.caption.copyWith(color: AppColors.warning)),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _BoaDetails extends StatelessWidget {
  final Screening screening;
  const _BoaDetails({required this.screening});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = screening;
    final trials = s.boaTrials ?? const <BoaTrialData>[];

    String resp(String r) => switch (r) {
          'y' => l.tr('respYes'),
          'n' => l.tr('respNo'),
          _ => l.tr('respUnsure'),
        };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l.tr('summary')),
        ClinicalCard(
          child: Column(
            children: [
              InfoRow(
                label: l.tr('stimulus'),
                value: trials.any((t) => t.isVoice)
                    ? '1 kHz warble + ${l.tr('btFreqVoice')} · 45 / 70 / 90 dB'
                    : '1 kHz warble · 45 / 70 / 90 dB',
              ),
              if (s.boaNoiseDb != null) InfoRow(label: l.tr('roomNoise'), value: '${s.boaNoiseDb!.toStringAsFixed(0)} dB'),
              if (s.boaAiAgreement != null)
                InfoRow(label: l.tr('aiAgreement'), value: '${(s.boaAiAgreement! * 100).toStringAsFixed(0)}%'),
              if (s.boaReliability != null)
                InfoRow(label: l.tr('reliability'), value: '${(s.boaReliability! * 100).toStringAsFixed(0)}%'),
              InfoRow(
                label: l.tr('sessionVideo'),
                value: s.videoUrl != null
                    ? l.tr('videoUploaded')
                    : ((s.boaVideoDurationMs ?? 0) > 0 ? l.tr('videoPending') : l.tr('videoNone')),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.l),
        SectionHeader(title: l.tr('trialsTitle', {'n': trials.length})),
        if (trials.isEmpty)
          ClinicalCard(child: Text(l.tr('noTrials'), style: AppTextStyles.bodyMedium))
        else
          ClinicalCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: Text(l.tr('colLevel'), style: AppTextStyles.overline)),
                      Expanded(flex: 4, child: Text(l.tr('colObserver'), style: AppTextStyles.overline)),
                      Expanded(flex: 4, child: Text(l.tr('colAi'), style: AppTextStyles.overline)),
                      Expanded(flex: 3, child: Text(l.tr('colLatency'), style: AppTextStyles.overline, textAlign: TextAlign.right)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                for (final t in trials)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                              t.isCatch
                                  ? l.tr('silentTrial')
                                  : '${t.dbLevel} dB${t.isVoice ? '\n${l.tr('btFreqVoice')}' : ''}',
                              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            t.isAutomatic ? '${resp(t.response)} (${l.tr('btByApp')})' : resp(t.response),
                            style: AppTextStyles.bodyMedium,
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            t.aiVerdict == null ? '—' : resp(t.aiVerdict!),
                            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.accent),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(t.latencyMs > 0 ? '${t.latencyMs} ms' : '—',
                              textAlign: TextAlign.right, style: AppTextStyles.bodySmall),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.s),
        Text(l.tr('aiAdvisoryNote'), style: AppTextStyles.bodySmall),
      ],
    );
  }
}
