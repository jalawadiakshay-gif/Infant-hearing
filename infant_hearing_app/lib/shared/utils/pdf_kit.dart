import 'dart:async';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Shared building blocks for Baalshravya's clinical PDFs (referral slip,
/// child record, ASHA monthly report).
class PdfKit {
  final pw.Font regular;
  final pw.Font bold;
  final List<pw.Font> fallbacks;

  PdfKit._(this.regular, this.bold, this.fallbacks);

  static final blue = PdfColor.fromHex('#0B63B6');
  static final grey = PdfColor.fromHex('#475569');
  static final line = PdfColor.fromHex('#D9E1EA');
  static final tint = PdfColor.fromHex('#EEF2F6');

  /// Noto fonts (Latin + Devanagari + Kannada) when they can be downloaded or
  /// are cached; built-in Helvetica when offline (Latin script only).
  static Future<PdfKit> load() async {
    try {
      const t = Duration(seconds: 6);
      final regular = await PdfGoogleFonts.notoSansRegular().timeout(t);
      final bold = await PdfGoogleFonts.notoSansBold().timeout(t);
      final fallbacks = <pw.Font>[
        await PdfGoogleFonts.notoSansDevanagariRegular().timeout(t),
        await PdfGoogleFonts.notoSansKannadaRegular().timeout(t),
      ];
      return PdfKit._(regular, bold, fallbacks);
    } catch (_) {
      return PdfKit._(pw.Font.helvetica(), pw.Font.helveticaBold(), const []);
    }
  }

  pw.ThemeData get theme => pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: fallbacks);

  pw.PageTheme pageTheme() => pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: theme,
      );

  /// Blue title bar with the document name on the left and meta on the right.
  pw.Widget header(String title, String subtitle, List<String> meta) => pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(color: blue, borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(title, style: pw.TextStyle(font: bold, fontSize: 15, color: PdfColors.white)),
                  pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [for (final m in meta) pw.Text(m, style: const pw.TextStyle(fontSize: 9, color: PdfColors.white))],
            ),
          ],
        ),
      );

  /// Bordered section with a small blue title.
  pw.Widget section(String title, List<pw.Widget> children) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 10),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: line),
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

  /// Label / value row.
  pw.Widget row(String label, String value, {double labelWidth = 150}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: labelWidth, child: pw.Text(label, style: pw.TextStyle(color: grey, fontSize: 10))),
            pw.Expanded(child: pw.Text(value.isEmpty ? '-' : value, style: pw.TextStyle(font: bold, fontSize: 10))),
          ],
        ),
      );

  /// Simple striped table. Empty lists render a "None" line.
  pw.Widget table(List<String> headers, List<List<String>> rows, {Map<int, pw.TableColumnWidth>? widths}) {
    if (rows.isEmpty) {
      return pw.Text('None recorded', style: pw.TextStyle(color: grey, fontSize: 10));
    }
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      columnWidths: widths,
      headerStyle: pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: blue),
      cellStyle: const pw.TextStyle(fontSize: 9),
      cellAlignment: pw.Alignment.centerLeft,
      headerAlignment: pw.Alignment.centerLeft,
      oddRowDecoration: pw.BoxDecoration(color: tint),
      border: pw.TableBorder.all(color: line, width: 0.5),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    );
  }

  pw.Widget footnote(String text) => pw.Text(text, style: pw.TextStyle(fontSize: 8, color: grey));
}
