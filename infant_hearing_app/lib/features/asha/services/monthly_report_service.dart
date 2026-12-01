import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/clinical/monthly_report.dart';
import '../../../data/models/v2/app_user.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/referral.dart';
import '../../../shared/utils/pdf_kit.dart';

/// One-page monthly activity report an ASHA worker hands to her ANM /
/// PHC supervisor (English, programme-reporting format).
class MonthlyReportService {
  static final _d = DateFormat('d MMM yyyy');

  Future<Uint8List> build({
    required MonthlyReport report,
    required AppUser asha,
    required List<Child> children,
    required List<Referral> referrals,
  }) async {
    final kit = await PdfKit.load();
    final month = DateFormat('MMMM yyyy').format(report.month);
    final byId = {for (final c in children) c.childId: c};
    final monthReferrals = referrals
        .where((r) => r.date.year == report.month.year && r.date.month == report.month.month)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    String pct(int part, int whole) => whole == 0 ? '-' : '${(part * 100 / whole).round()}%';

    final doc = pw.Document(title: 'Monthly report $month - ${asha.name}', author: 'Baalshravya');
    doc.addPage(pw.MultiPage(
      pageTheme: kit.pageTheme(),
      build: (_) => [
        kit.header(
          'MONTHLY ACTIVITY REPORT',
          'Infant hearing screening - Baalshravya',
          [month, 'Printed ${_d.format(DateTime.now())}'],
        ),
        pw.SizedBox(height: 12),
        kit.section('ASHA worker', [
          kit.row('Name', asha.name),
          kit.row('ASHA ID', asha.ashaId ?? '-'),
          kit.row('Health centre', asha.phc ?? '-'),
          kit.row('Village / district', [asha.village, asha.district].whereType<String>().where((s) => s.isNotEmpty).join(', ')),
          kit.row('Mobile', asha.phone),
        ]),
        kit.section('Indicators', [
          kit.table(
            ['Indicator', 'This month'],
            [
              ['Infants registered', '${report.registered}'],
              ['Screenings done (questionnaire / BOA)', '${report.screeningsTotal} (${report.questionnaires} / ${report.boaTests})'],
              ['Infants screened', '${report.childrenScreened}'],
              ['Results: pass / monitor / refer', '${report.pass} / ${report.monitor} / ${report.refer}'],
              ['First screenings', '${report.firstScreenings}'],
              ['  of which by 1 month of age (EHDI)',
                  '${report.firstScreenedBy1Month} (${pct(report.firstScreenedBy1Month, report.firstScreenings)})'],
              ['Referrals made', '${report.referralsMade}'],
              ['Diagnostic results recorded', '${report.diagnosesRecorded}'],
              ['Hearing loss confirmed', '${report.hearingLossConfirmed}'],
              ['Follow-up visits completed', '${report.visitsCompleted}'],
              ['Visits not possible (refused / moved)', '${report.visitsNotPossible}'],
              ['Visits overdue at month end', '${report.visitsOverdue}'],
            ],
            widths: {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(1)},
          ),
        ]),
        kit.section('Registrations by village', [
          kit.table(
            ['Village', 'Infants registered'],
            [for (final e in report.villages.entries) [e.key, '${e.value}']],
          ),
        ]),
        kit.section('Referral register (${monthReferrals.length})', [
          kit.table(
            ['Date', 'Child', 'Child ID', 'Referred to', 'Status'],
            [
              for (final r in monthReferrals)
                [
                  _d.format(r.date),
                  byId[r.childId]?.name ?? '-',
                  byId[r.childId]?.childCode ?? '-',
                  r.hospital.isEmpty ? 'Not chosen' : r.hospital,
                  r.status,
                ],
            ],
          ),
        ]),
        pw.SizedBox(height: 24),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('ASHA signature: ____________________', style: const pw.TextStyle(fontSize: 10)),
            pw.Text('ANM / supervisor: ____________________', style: const pw.TextStyle(fontSize: 10)),
          ],
        ),
        pw.SizedBox(height: 10),
        kit.footnote('Generated from records saved in the Baalshravya app. Screening results are not a diagnosis.'),
      ],
    ));
    return doc.save();
  }
}
