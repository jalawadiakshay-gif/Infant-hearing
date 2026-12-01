import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Locale;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/clinical/result_level.dart';
import '../../../core/clinical/risk_flags.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/referral.dart';
import '../../../data/models/v2/screening.dart';

/// One-page referral slip the family carries to the audiology / ENT centre.
///
/// Written in English (the language of hospital records) with the child's
/// details, the screening findings and the reason for referral, plus a tear-
/// off section for the receiving clinician to record the diagnostic outcome.
class ReferralSlipService {
  static final _date = DateFormat('d MMM yyyy');

  Future<(pw.Font, pw.Font, List<pw.Font>)> _fonts() async {
    try {
      final regular = await PdfGoogleFonts.notoSansRegular().timeout(const Duration(seconds: 6));
      final bold = await PdfGoogleFonts.notoSansBold().timeout(const Duration(seconds: 6));
      final fallbacks = <pw.Font>[
        await PdfGoogleFonts.notoSansDevanagariRegular().timeout(const Duration(seconds: 6)),
        await PdfGoogleFonts.notoSansKannadaRegular().timeout(const Duration(seconds: 6)),
      ];
      return (regular, bold, fallbacks);
    } catch (_) {
      // Offline and fonts not cached: built-in fonts (Latin script only).
      return (pw.Font.helvetica(), pw.Font.helveticaBold(), <pw.Font>[]);
    }
  }

  Future<Uint8List> build({
    required Child child,
    required Referral referral,
    required AppLocalizations l,
    Screening? latest,
    String? referredByName,
    String? referredByPhone,
    String? referredByRole,
  }) async {
    final (regular, bold, fallbacks) = await _fonts();
    final doc = pw.Document(
      title: 'Referral slip - ${child.name}',
      author: 'Baalshravya',
    );

    final blue = PdfColor.fromHex('#0B63B6');
    final grey = PdfColor.fromHex('#475569');
    final light = PdfColor.fromHex('#EEF2F6');

    pw.Widget row(String label, String value) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(width: 150, child: pw.Text(label, style: pw.TextStyle(color: grey, fontSize: 10))),
              pw.Expanded(child: pw.Text(value.isEmpty ? '-' : value, style: pw.TextStyle(font: bold, fontSize: 10))),
            ],
          ),
        );

    pw.Widget section(String title, List<pw.Widget> children) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColor.fromHex('#D9E1EA')),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(title.toUpperCase(), style: pw.TextStyle(font: bold, fontSize: 9, color: blue, letterSpacing: 0.8)),
              pw.SizedBox(height: 6),
              ...children,
            ],
          ),
        );

    final gender = switch (child.gender.toLowerCase()) {
      'm' || 'male' => 'Male',
      'f' || 'female' => 'Female',
      '' => '-',
      _ => 'Other',
    };
    // Hospital records are kept in English, whatever the app language.
    final en = AppLocalizations(const Locale('en'));
    await en.load();
    final risks = riskFlagKeys(child).map((k) => en.tr(k)).join(', ');
    final level = ResultLevel.of(latest?.result ?? child.lastScreeningResult ?? child.status);
    final levelText = switch (level) {
      ResultLevel.pass => 'PASS',
      ResultLevel.monitor => 'MONITOR',
      ResultLevel.refer => 'REFER',
      ResultLevel.pending => 'NOT SCREENED',
    };

    String findings = '-';
    if (latest != null && latest.isBoa) {
      final boaTrials = (latest.boaTrials ?? []).where((t) => !t.isCatch).toList();
      final trials = boaTrials.map((t) {
        final r = switch (t.response) { 'y' => 'response', 'n' => 'no response', _ => 'uncertain' };
        return '${t.dbLevel} dB ${t.isVoice ? 'voice' : 'tone'}: $r';
      }).join('; ');
      final sounds = boaTrials.any((t) => t.isVoice) ? '1 kHz warble tone and "ba ba ba" voice' : '1 kHz warble tone';
      findings = 'BOA (behavioural observation audiometry), $sounds, 3 s each. ${trials.isEmpty ? '' : trials}';
    } else if (latest != null) {
      findings = 'Risk questionnaire score ${latest.qRiskPct?.toStringAsFixed(0) ?? '-'}% '
          '(age ${latest.qAgeMonths ?? child.ageMonths} months).';
    }

    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: fallbacks),
        ),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(color: blue, borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('HEARING REFERRAL SLIP', style: pw.TextStyle(font: bold, fontSize: 16, color: PdfColors.white)),
                      pw.Text('Baalshravya infant hearing screening programme',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Date: ${_date.format(referral.date)}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
                      pw.Text('Ref: ${referral.referralId.length > 8 ? referral.referralId.substring(0, 8).toUpperCase() : referral.referralId}',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            section('Child', [
              row('Name', child.name),
              row('Child ID', child.childCode ?? child.childId),
              row('Date of birth / age', '${_date.format(child.dob)}  (${child.ageMonths} months)'),
              row('Sex', gender),
              row('Parent / guardian', child.parentName),
              row('Contact number', child.parentPhone),
              if ((child.village ?? '').isNotEmpty) row('Village / address', child.village!),
            ]),
            section('Birth history & risk factors', [
              row('Birth weight', child.birthWeight != null ? '${child.birthWeight} kg' : '-'),
              row('Gestational age', child.gestationalAge != null ? '${child.gestationalAge} weeks' : '-'),
              row('NICU admission', child.riskNicu ? 'Yes${child.nicuDuration != null ? ' (${child.nicuDuration} days)' : ''}' : 'No'),
              row('Risk indicators', risks.isEmpty ? 'None recorded' : risks),
            ]),
            section('Screening findings', [
              row('Latest result', levelText),
              row('Screening date', latest != null ? _date.format(latest.date) : '-'),
              row('Findings', findings),
            ]),
            section('Referral', [
              row('Referred to', referral.hospital.isEmpty ? 'Nearest audiology / ENT centre' : referral.hospital),
              row('Reason', referral.reason),
              if ((referral.notes ?? '').isNotEmpty) row('Notes', referral.notes!),
              row('Requested', 'Diagnostic audiological evaluation (OAE / ABR) and ENT review'),
              row('Referred by', [referredByName, referredByRole, referredByPhone].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
            ]),
            pw.Spacer(),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(color: light, borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('FOR THE RECEIVING CLINICIAN', style: pw.TextStyle(font: bold, fontSize: 9, color: blue)),
                  pw.SizedBox(height: 8),
                  pw.Text('Tests done:  [ ] OAE   [ ] ABR   [ ] Tympanometry   [ ] Other: ____________', style: const pw.TextStyle(fontSize: 10)),
                  pw.SizedBox(height: 8),
                  pw.Text('Outcome:  [ ] Normal hearing   [ ] Hearing loss - Right / Left / Both   [ ] Repeat test on ________', style: const pw.TextStyle(fontSize: 10)),
                  pw.SizedBox(height: 14),
                  pw.Text('Clinician name & signature: _______________________________     Date: ____________', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'This slip reports a SCREENING result, not a diagnosis. Please return the outcome to the family '
              'and to the referring health worker. India targets: screening by 1 month, diagnosis by 3 months, '
              'intervention by 6 months (EHDI 1-3-6).',
              style: pw.TextStyle(fontSize: 8, color: grey),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  /// Opens the system print / share dialog for the slip.
  Future<void> share({
    required Child child,
    required Referral referral,
    required AppLocalizations l,
    Screening? latest,
    String? referredByName,
    String? referredByPhone,
    String? referredByRole,
  }) async {
    final bytes = await build(
      child: child,
      referral: referral,
      l: l,
      latest: latest,
      referredByName: referredByName,
      referredByPhone: referredByPhone,
      referredByRole: referredByRole,
    );
    final safeName = child.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    await Printing.sharePdf(bytes: bytes, filename: 'Referral_slip_$safeName.pdf');
  }
}
