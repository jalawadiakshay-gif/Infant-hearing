import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../domain/boa_models.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';

enum BoaReportType { parent, clinical }

class BoaReportService {
  late pw.Font _fontRegular;
  late pw.Font _fontBold;
  late List<pw.Font> _fontFallbacks;

  Future<void> _initFonts() async {
    _fontRegular = await PdfGoogleFonts.notoSansRegular();
    _fontBold = await PdfGoogleFonts.notoSansBold();
    _fontFallbacks = [
      await PdfGoogleFonts.notoSansDevanagariRegular(),
      await PdfGoogleFonts.notoSansKannadaRegular(),
    ];
  }

  pw.TextStyle _textStyle({
    bool isBold = false,
    double fontSize = 10,
    PdfColor color = PdfColors.black,
  }) {
    return pw.TextStyle(
      font: isBold ? _fontBold : _fontRegular,
      fontFallback: _fontFallbacks,
      fontSize: fontSize,
      color: color,
    );
  }

  Future<pw.Document> _createDocument({
    required BoaReportType reportType,
    required String babyName,
    required String age,
    required String screeningId,
    required BoaOutcome outcome,
    required List<BoaTrial> trials,
    required AppLocalizations l10n,
    DateTime? screeningDate,
    String? childCode,
  }) async {
    await _initFonts();
    final pdf = pw.Document();

    final theme = pw.ThemeData.withFont(
      base: _fontRegular,
      bold: _fontBold,
      fontFallback: _fontFallbacks,
    );

    final isClinical = reportType == BoaReportType.clinical;

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(30),
        ),
        build: (pw.Context context) {
          return [
            _buildHeader(isClinical, l10n),
            pw.SizedBox(height: 20),
            _buildChildInfo(babyName, age, screeningId, l10n, screeningDate: screeningDate, childCode: childCode),
            pw.SizedBox(height: 20),
            _buildOutcomeHeroCard(outcome, l10n),
            pw.SizedBox(height: 15),
            _buildRecommendation(outcome, l10n),
            pw.SizedBox(height: 20),
            _buildScreeningTimeline(l10n),
            pw.SizedBox(height: 20),
            _buildFollowUpActions(outcome, l10n),

            if (isClinical) ...[
              pw.SizedBox(height: 30),
              _buildClinicalSummary(outcome, l10n),
              pw.SizedBox(height: 20),
              _buildDetailedTrials(trials, l10n),
            ],

            pw.SizedBox(height: 30),
            _buildNoticeBox(l10n),
            pw.SizedBox(height: 20),
            _buildFooter(screeningId, isClinical, l10n),
          ];
        },
      ),
    );

    return pdf;
  }

  // _generateQrPayload removed

  pw.Widget _buildHeader(bool isClinical, AppLocalizations l10n) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Baalshravya', style: _textStyle(isBold: true, fontSize: 24, color: PdfColors.blue900)),
            pw.Text(l10n.pdfEarlyDetection, style: _textStyle(fontSize: 10, color: PdfColors.grey700)),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              isClinical ? l10n.pdfClinicalScreeningReport : l10n.pdfParentScreeningReport,
              style: _textStyle(isBold: true, fontSize: 14),
            ),
            pw.Text('${l10n.pdfGeneratedOn}: ${DateTime.now().toLocal().toString().split(' ')[0]}', style: _textStyle(fontSize: 10)),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildChildInfo(String name, String age, String screeningId, AppLocalizations l10n,
      {DateTime? screeningDate, String? childCode}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(15),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(l10n.pdfChildInformation, style: _textStyle(isBold: true, fontSize: 12, color: PdfColors.blue900)),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 5),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _infoRow(l10n.pdfChildName, name),
                    if (childCode != null && childCode.isNotEmpty) _infoRow(l10n.tr('childId'), childCode),
                    _infoRow(l10n.pdfAgeLabel, _ageText(age, l10n)),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _infoRow(l10n.pdfScreeningDate, _ymd(screeningDate ?? DateTime.now())),
                    _infoRow(l10n.pdfScreeningId, screeningId),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// "3" -> "3 months", "1" -> "1 month"; text that already carries its unit is kept as is.
  static String _ageText(String age, AppLocalizations l10n) {
    final n = int.tryParse(age.trim());
    if (n == null) return age;
    return '$n ${n == 1 ? l10n.tr('pdfMonth') : l10n.pdfMonths}';
  }

  static String _ymd(DateTime d) => d.toLocal().toString().split(' ')[0];

  pw.Widget _infoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(width: 90, child: pw.Text(label, style: _textStyle(fontSize: 10, color: PdfColors.grey700))),
          pw.Text(': ', style: _textStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Expanded(child: pw.Text(value, style: _textStyle(isBold: true, fontSize: 10))),
        ],
      ),
    );
  }

  pw.Widget _buildOutcomeHeroCard(BoaOutcome outcome, AppLocalizations l10n) {
    PdfColor bgColor;
    PdfColor borderColor;
    PdfColor textColor;
    String title;

    switch (outcome) {
      case BoaOutcome.favorableHearingResponse:
        bgColor = PdfColor.fromHex('#E8F5E9');
        borderColor = PdfColor.fromHex('#4CAF50');
        textColor = PdfColor.fromHex('#2E7D32');
        title = l10n.pdfScreeningPassed;
        break;
      case BoaOutcome.monitor:
        bgColor = PdfColor.fromHex('#FFF3E0');
        borderColor = PdfColor.fromHex('#FF9800');
        textColor = PdfColor.fromHex('#E65100');
        title = l10n.pdfMonitorFollowUp;
        break;
      case BoaOutcome.suspectedHearingLoss:
        bgColor = PdfColor.fromHex('#FFEBEE');
        borderColor = PdfColor.fromHex('#F44336');
        textColor = PdfColor.fromHex('#C62828');
        title = l10n.pdfFurtherEvaluation;
        break;
    }

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 15, horizontal: 20),
      decoration: pw.BoxDecoration(
        color: bgColor,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: borderColor, width: 2),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(l10n.pdfOverallResult.toUpperCase(), style: _textStyle(fontSize: 10, color: textColor)),
          pw.SizedBox(height: 5),
          pw.Text(title, style: _textStyle(isBold: true, fontSize: 18, color: textColor)),
        ],
      ),
    );
  }

  pw.Widget _buildRecommendation(BoaOutcome outcome, AppLocalizations l10n) {
    String text;
    switch (outcome) {
      case BoaOutcome.favorableHearingResponse:
        text = l10n.pdfPassRecommendation;
        break;
      case BoaOutcome.monitor:
        text = '${l10n.pdfMonitorRecommendation1} ${l10n.pdfMonitorRecommendation2}';
        break;
      case BoaOutcome.suspectedHearingLoss:
        text = l10n.pdfReferRecommendation;
        break;
    }

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(l10n.pdfRecommendation, style: _textStyle(isBold: true, fontSize: 12, color: PdfColors.blue900)),
          pw.SizedBox(height: 5),
          pw.Text(text, style: _textStyle(fontSize: 11)),
        ],
      ),
    );
  }

  pw.Widget _buildScreeningTimeline(AppLocalizations l10n) {
    return pw.Container(
      width: double.infinity,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(l10n.pdfScreeningTimeline, style: _textStyle(isBold: true, fontSize: 12, color: PdfColors.blue900)),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 5),
          // Both are completed since we are showing the BOA report
          _timelineRow(l10n.pdfPhase1Questionnaire, l10n.pdfTimelineCompleted, true),
          _timelineRow(l10n.pdfPhase2Boa, l10n.pdfTimelineCompleted, true),
        ],
      ),
    );
  }

  pw.Widget _timelineRow(String title, String status, bool isCompleted) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        children: [
          pw.Container(
            width: 12,
            height: 12,
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              color: isCompleted ? PdfColors.green : PdfColors.grey400,
            ),
            child: pw.Center(
              // Drawn tick: the bundled fonts have no check-mark glyph.
              child: isCompleted
                  ? pw.CustomPaint(
                      size: const PdfPoint(12, 12),
                      painter: (canvas, size) => canvas
                        ..setStrokeColor(PdfColors.white)
                        ..setLineWidth(1.4)
                        ..moveTo(3, 6.2)
                        ..lineTo(5.2, 4)
                        ..lineTo(9, 8.2)
                        ..strokePath(),
                    )
                  : pw.SizedBox(),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Text(title, style: _textStyle(fontSize: 10, isBold: isCompleted)),
          pw.Spacer(),
          pw.Text(status, style: _textStyle(fontSize: 10, color: isCompleted ? PdfColors.green700 : PdfColors.grey600)),
        ],
      ),
    );
  }

  pw.Widget _buildFollowUpActions(BoaOutcome outcome, AppLocalizations l10n) {
    List<String> actions = [];
    switch (outcome) {
      case BoaOutcome.favorableHearingResponse:
        actions = [l10n.pdfContinueMonitoring];
        break;
      case BoaOutcome.monitor:
        actions = [l10n.pdfRepeatScreening1Month, l10n.pdfContinueMonitoring];
        break;
      case BoaOutcome.suspectedHearingLoss:
        actions = [l10n.pdfScheduleAudiology, l10n.pdfVisitJNMC];
        break;
    }

    return pw.Container(
      width: double.infinity,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(l10n.pdfFollowUpActions, style: _textStyle(isBold: true, fontSize: 12, color: PdfColors.blue900)),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 5),
          ...actions.map((action) => pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2),
            child: pw.Row(
              children: [
                pw.Text('• ', style: _textStyle(isBold: true, fontSize: 12, color: PdfColors.blue700)),
                pw.Text(action, style: _textStyle(fontSize: 11)),
              ],
            ),
          )),
        ],
      ),
    );
  }

  pw.Widget _buildNoticeBox(AppLocalizations l10n) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#FFFDE7'),
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColor.fromHex('#FBC02D')),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Drawn warning badge: the bundled fonts have no warning-sign glyph.
          pw.Container(
            width: 14,
            height: 14,
            margin: const pw.EdgeInsets.only(right: 6, top: 1),
            decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, color: PdfColor.fromHex('#F57F17')),
            child: pw.Center(child: pw.Text('!', style: _textStyle(isBold: true, fontSize: 9, color: PdfColors.white))),
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(l10n.pdfImportantNotice, style: _textStyle(isBold: true, fontSize: 10, color: PdfColor.fromHex('#F57F17'))),
                pw.SizedBox(height: 2),
                pw.Text(l10n.pdfDisclaimerText, style: _textStyle(fontSize: 9, color: PdfColors.grey800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(String screeningId, bool isClinical, AppLocalizations l10n) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Baalshravya ${l10n.appLabel}', style: _textStyle(isBold: true, fontSize: 9, color: PdfColors.grey600)),
            pw.Text('${l10n.pdfVersion} 1.0', style: _textStyle(fontSize: 8, color: PdfColors.grey500)),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildClinicalSummary(BoaOutcome outcome, AppLocalizations l10n) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(l10n.pdfClinicalSummary, style: _textStyle(isBold: true, fontSize: 14, color: PdfColors.blue900)),
        pw.Divider(color: PdfColors.grey400),
        pw.SizedBox(height: 5),
        pw.Text(outcome.explanation, style: _textStyle(fontSize: 11)),
      ],
    );
  }

  pw.Widget _buildDetailedTrials(List<BoaTrial> trials, AppLocalizations l10n) {
    pw.Widget cell(String text, {bool bold = false}) => pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: pw.Text(text, style: _textStyle(isBold: bold, fontSize: bold ? 9 : 8)),
        );
    String observer(BoaResponse r) {
      switch (r) {
        case BoaResponse.responseDetected: return 'Response observed';
        case BoaResponse.noResponse:       return l10n.boaNoResponse;
        case BoaResponse.uncertain:        return l10n.boaUncertain;
      }
    }
    String ai(BoaTrial t) {
      final a = t.analysis;
      if (a == null) return 'Unavailable';
      if (a.verdict != BoaAiVerdict.response) return a.verdict.label;
      final lat = a.latencyMs != null ? ', ${a.latencyMs} ms' : '';
      return '${a.responseType.label}$lat (${(a.confidence * 100).round()}%)';
    }
    String video(int? ms) {
      if (ms == null) return '-';
      final s = ms ~/ 1000;
      return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Trial Details', style: _textStyle(isBold: true, fontSize: 12)),
        pw.SizedBox(height: 5),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: const {
            0: pw.FixedColumnWidth(22),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2.4),
            3: pw.FlexColumnWidth(3.6),
            4: pw.FixedColumnWidth(40),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                cell('#', bold: true),
                cell('Stimulus', bold: true),
                cell('Answer', bold: true),
                cell('AI motion analysis (advisory)', bold: true),
                cell('Video', bold: true),
              ],
            ),
            ...trials.asMap().entries.map((e) {
              final t = e.value;
              return pw.TableRow(children: [
                cell('${e.key + 1}'),
                cell(t.isCatchTrial ? l10n.boaCatchTrial : '${t.dbLevel.label}\n${t.frequency.label}'),
                cell('${observer(t.response)}\n'
                    '(${t.decidedBy == BoaDecider.app ? 'automatic' : 'observer'})'),
                cell(ai(t)),
                cell(video(t.videoOffsetMs)),
              ]);
            }),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Each stimulus lasts 3 s: a 1 kHz warble tone, followed at the same level by a '
          'spoken "ba ba ba" voice if there was no reaction to the tone. Answers marked '
          '"automatic" come from the AI motion analysis of the 3 s of sound (infant movement '
          'compared with the pre-stimulus baseline), shown to the observer and not changed; '
          'answers marked "observer" were entered by the person watching. This is a screening '
          'aid, not a diagnosis. Video times refer to the stored session recording.',
          style: _textStyle(fontSize: 7),
        ),
      ],
    );
  }

  Future<Uint8List> generateReportBytes({
    required BoaReportType reportType,
    required String babyName,
    required String age,
    required String screeningId,
    required BoaOutcome outcome,
    required List<BoaTrial> trials,
    required AppLocalizations l10n,
    DateTime? screeningDate,
    String? childCode,
  }) async {
    final pdf = await _createDocument(
      reportType: reportType,
      babyName: babyName,
      age: age,
      screeningId: screeningId,
      outcome: outcome,
      trials: trials,
      l10n: l10n,
      screeningDate: screeningDate,
      childCode: childCode,
    );
    return await pdf.save();
  }

  Future<void> generateAndShareReport({
    required BoaReportType reportType,
    required String babyName,
    required String age,
    required String screeningId,
    required BoaOutcome outcome,
    required List<BoaTrial> trials,
    required AppLocalizations l10n,
    DateTime? screeningDate,
    String? childCode,
  }) async {
    final bytes = await generateReportBytes(
      reportType: reportType,
      babyName: babyName,
      age: age,
      screeningId: screeningId,
      outcome: outcome,
      trials: trials,
      l10n: l10n,
      screeningDate: screeningDate,
      childCode: childCode,
    );

    final typeStr = reportType == BoaReportType.clinical ? 'Clinical' : 'Parent';
    await Printing.sharePdf(bytes: bytes, filename: 'Baalshravya_BOA_${typeStr}_Report_$babyName.pdf');
  }
}
