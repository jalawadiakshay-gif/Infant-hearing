import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/monthly_report.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../baby/providers/baby_provider.dart';
import '../../care/providers/care_provider.dart';
import '../providers/asha_provider.dart';
import '../services/monthly_report_service.dart';

/// Month-by-month activity summary for the ASHA worker, exportable as a PDF
/// for her ANM / PHC supervisor.
class AshaMonthlyReportScreen extends StatefulWidget {
  const AshaMonthlyReportScreen({super.key});

  @override
  State<AshaMonthlyReportScreen> createState() => _AshaMonthlyReportScreenState();
}

class _AshaMonthlyReportScreenState extends State<AshaMonthlyReportScreen> {
  late DateTime _month;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  Future<void> _export(MonthlyReport report) async {
    final l = AppLocalizations.of(context);
    final asha = context.read<AshaProvider>().asha;
    // All babies, also those since moved to another worker (for names).
    final babies = context.read<BabyProvider>().allBabies;
    // The referral register lists the worker's own referrals (as counted).
    final uid = context.read<CareProvider>().uid;
    final referrals = context.read<CareProvider>().referrals.where((r) => r.ashaId == uid).toList();
    final messenger = ScaffoldMessenger.of(context);
    if (asha == null) return;
    setState(() => _exporting = true);
    try {
      final bytes = await MonthlyReportService().build(
        report: report,
        asha: asha,
        children: babies,
        referrals: referrals,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Baalshravya_monthly_report_${DateFormat('yyyy_MM').format(_month)}.pdf',
      );
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.tr('pdfFailed')), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Her registrations count also for babies since moved to another worker.
    final babies = context.watch<BabyProvider>().allBabies;
    final care = context.watch<CareProvider>();
    final report = MonthlyReport.compute(
      month: _month,
      children: babies,
      screenings: care.myScreenings,
      referrals: care.referrals,
      followups: care.allFollowups,
      workerUid: care.uid,
      otherScreenings: care.watchedChildScreenings,
    );
    final pct = report.firstScreenings == 0
        ? '—'
        : '${(report.firstScreenedBy1Month * 100 / report.firstScreenings).round()}%';

    Widget row(String label, String value, {Color? color}) => InfoRow(label: label, value: value, valueColor: color);

    return Scaffold(
      appBar: AppBar(title: Text(l.tr('monthlyReport'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
          child: ElevatedButton.icon(
            onPressed: _exporting ? null : () => _export(report),
            icon: _exporting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.picture_as_pdf_rounded),
            label: Text(l.tr('sharePdfReport')),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          ClinicalCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s, vertical: AppSpacing.s),
            child: Row(
              children: [
                IconButton(
                  tooltip: l.tr('previousMonth'),
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                ),
                Expanded(
                  child: Text(
                    DateFormat('MMMM yyyy').format(_month),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h3,
                  ),
                ),
                IconButton(
                  tooltip: l.tr('nextMonth'),
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: _isCurrentMonth ? null : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                ),
              ],
            ),
          ),
          if (_isCurrentMonth) ...[
            const SizedBox(height: AppSpacing.s),
            Text(l.tr('monthInProgress'), style: AppTextStyles.bodySmall),
          ],
          const SizedBox(height: AppSpacing.l),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.s,
            crossAxisSpacing: AppSpacing.s,
            childAspectRatio: 1.9,
            children: [
              MetricTile(label: l.tr('metricRegistered'), value: '${report.registered}', icon: Icons.child_care_rounded),
              MetricTile(
                label: l.tr('metricScreenings'),
                value: '${report.screeningsTotal}',
                icon: Icons.fact_check_rounded,
                color: AppColors.secondary,
              ),
              MetricTile(
                label: l.tr('metricReferralsMade'),
                value: '${report.referralsMade}',
                icon: Icons.local_hospital_rounded,
                color: AppColors.error,
              ),
              MetricTile(
                label: l.tr('metricVisitsDone'),
                value: '${report.visitsCompleted}',
                icon: Icons.event_available_rounded,
                color: AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          SectionHeader(title: l.tr('screeningSection')),
          ClinicalCard(
            child: Column(
              children: [
                row(l.tr('rptQuestionnaires'), '${report.questionnaires}'),
                row(l.tr('rptBoaTests'), '${report.boaTests}'),
                row(l.tr('rptChildrenScreened'), '${report.childrenScreened}'),
                row(l.tr('statusPass'), '${report.pass}', color: AppColors.success),
                row(l.tr('statusMonitor'), '${report.monitor}', color: AppColors.warning),
                row(l.tr('statusRefer'), '${report.refer}', color: AppColors.error),
                row(l.tr('rptFirstScreenings'), '${report.firstScreenings}'),
                row(l.tr('rptBy1Month'), '${report.firstScreenedBy1Month} ($pct)'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          SectionHeader(title: l.tr('followupSection')),
          ClinicalCard(
            child: Column(
              children: [
                row(l.tr('rptDiagnoses'), '${report.diagnosesRecorded}'),
                row(l.tr('rptHearingLoss'), '${report.hearingLossConfirmed}',
                    color: report.hearingLossConfirmed > 0 ? AppColors.error : null),
                row(l.tr('rptVisitsNotPossible'), '${report.visitsNotPossible}'),
                row(l.tr('rptVisitsOverdue'), '${report.visitsOverdue}',
                    color: report.visitsOverdue > 0 ? AppColors.error : null),
              ],
            ),
          ),
          if (report.villages.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.l),
            SectionHeader(title: l.tr('rptVillages')),
            ClinicalCard(
              child: Column(
                children: [for (final e in report.villages.entries) row(e.key, '${e.value}')],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.l),
          Text(l.tr('rptFooter'), style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}
