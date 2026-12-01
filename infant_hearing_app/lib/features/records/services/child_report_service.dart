import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Locale;
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/clinical/ehdi_timeline.dart';
import '../../../core/clinical/result_level.dart';
import '../../../core/clinical/risk_flags.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../data/models/v2/screening.dart';
import '../../../shared/utils/pdf_kit.dart';
import '../../care/providers/care_provider.dart';

/// Complete hearing-screening record of one child (for the clinic, the
/// supervisor or the family). Written in English — the language of
/// hospital records — whatever the app language.
class ChildReportService {
  static final _d = DateFormat('d MMM yyyy');

  Future<Uint8List> build({
    required Child child,
    required List<Screening> screenings,
    required List<Followup> followups,
    required List<Referral> referrals,
    String? preparedBy,
  }) async {
    final kit = await PdfKit.load();
    final en = AppLocalizations(const Locale('en'));
    await en.load();

    String result(String r) => switch (ResultLevel.of(r)) {
          ResultLevel.pass => 'PASS',
          ResultLevel.monitor => 'MONITOR',
          ResultLevel.refer => 'REFER',
          ResultLevel.pending => '-',
        };

    String details(Screening s) {
      if (s.isQuestionnaire) {
        return 'Risk score ${s.qRiskPct?.toStringAsFixed(0) ?? '-'}%, age ${s.qAgeMonths ?? '-'} m';
      }
      final trials = (s.boaTrials ?? const <BoaTrialData>[])
          .where((t) => !t.isCatch)
          .map((t) => '${t.dbLevel} dB${t.isVoice ? ' voice' : ''} '
              '${switch (t.response) { 'y' => 'response', 'n' => 'no response', _ => 'unsure' }}')
          .join('; ');
      return trials.isEmpty ? 'BOA' : trials;
    }

    final gender = switch (child.gender.toLowerCase()) {
      'm' || 'male' => 'Male',
      'f' || 'female' => 'Female',
      '' => '-',
      _ => 'Other',
    };
    final steps = EhdiTimeline.forChild(child, referrals: referrals);
    String ehdi(EhdiState s) => switch (s) {
          EhdiState.done => 'Done',
          EhdiState.due => 'Due',
          EhdiState.overdue => 'OVERDUE',
          EhdiState.waiting => 'Waiting',
          EhdiState.notNeeded => 'Not needed',
        };

    final doc = pw.Document(title: 'Hearing record - ${child.name}', author: 'Baalshravya');
    doc.addPage(pw.MultiPage(
      pageTheme: kit.pageTheme(),
      build: (_) => [
        kit.header(
          'CHILD HEARING SCREENING RECORD',
          'Baalshravya infant hearing screening programme',
          ['Printed ${_d.format(DateTime.now())}', 'ID ${child.childCode ?? child.childId}'],
        ),
        pw.SizedBox(height: 12),
        kit.section('Child', [
          kit.row('Name', child.name),
          kit.row('Child ID', child.childCode ?? child.childId),
          if ((child.rchId ?? '').isNotEmpty) kit.row('RCH / MCP number', child.rchId!),
          kit.row('Date of birth / age', '${_d.format(child.dob)}  (${child.ageMonths} months)'),
          kit.row('Sex', gender),
          kit.row('Parent / guardian', child.parentName),
          kit.row('Contact number', child.parentPhone),
          if ((child.village ?? '').isNotEmpty) kit.row('Village / area', child.village!),
        ]),
        kit.section('Birth history & risk factors', [
          kit.row('Birth weight', child.birthWeight != null ? '${child.birthWeight} kg' : '-'),
          kit.row('Gestational age', child.gestationalAge != null ? '${child.gestationalAge} weeks' : '-'),
          kit.row('NICU admission',
              child.riskNicu ? 'Yes${child.nicuDuration != null ? ' (${child.nicuDuration} days)' : ''}' : 'No'),
          kit.row('Risk indicators',
              riskFlagKeys(child).isEmpty ? 'None recorded' : riskFlagKeys(child).map(en.tr).join(', ')),
        ]),
        kit.section('EHDI 1-3-6 status', [
          kit.table(
            ['Goal', 'Target date', 'Status'],
            [
              ['Screening by 1 month', _d.format(steps[0].deadline), ehdi(steps[0].state)],
              ['Diagnosis by 3 months (if referred)', _d.format(steps[1].deadline), ehdi(steps[1].state)],
              ['Intervention by 6 months (if hearing loss)', _d.format(steps[2].deadline), ehdi(steps[2].state)],
            ],
          ),
        ]),
        kit.section('Screenings (${screenings.length})', [
          kit.table(
            ['Date', 'Test', 'Result', 'Details'],
            [
              for (final s in screenings)
                [_d.format(s.date), s.isBoa ? 'BOA' : 'Questionnaire', result(s.result), details(s)],
            ],
            widths: {
              0: const pw.FixedColumnWidth(70),
              1: const pw.FixedColumnWidth(80),
              2: const pw.FixedColumnWidth(60),
              3: const pw.FlexColumnWidth(),
            },
          ),
        ]),
        kit.section('Follow-up visits (${followups.length})', [
          kit.table(
            ['Date', 'Purpose', 'Status', 'Notes'],
            [
              for (final f in followups)
                [
                  _d.format(f.visitDate),
                  en.tr(followupPurposeKey(f.purpose)),
                  f.completed ? en.tr(visitOutcomeKey(f.outcome)) : (f.isOverdue ? 'Overdue' : 'Open'),
                  f.notes ?? '',
                ],
            ],
            widths: {
              0: const pw.FixedColumnWidth(70),
              1: const pw.FixedColumnWidth(110),
              2: const pw.FixedColumnWidth(70),
              3: const pw.FlexColumnWidth(),
            },
          ),
        ]),
        kit.section('Referrals (${referrals.length})', [
          kit.table(
            ['Date', 'Referred to', 'Status', 'Diagnostic result'],
            [
              for (final r in referrals)
                [
                  _d.format(r.date),
                  r.hospital.isEmpty ? 'Not chosen' : r.hospital,
                  en.tr(referralStatusKey(r.status)),
                  en.tr(referralOutcomeKey(r.outcome)),
                ],
            ],
          ),
        ]),
        if (preparedBy != null && preparedBy.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          kit.row('Prepared by', preparedBy),
        ],
        pw.SizedBox(height: 10),
        kit.footnote(
          'Screening results are not a diagnosis. Diagnosis requires audiological evaluation (OAE / ABR). '
          'EHDI goals: screening by 1 month, diagnosis by 3 months, intervention by 6 months.',
        ),
      ],
    ));
    return doc.save();
  }
}
