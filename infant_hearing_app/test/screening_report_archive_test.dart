import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/data/services/v2/app_firestore_service.dart';
import 'package:infant_hearing_app/data/services/v2/media_upload_queue.dart';
import 'package:infant_hearing_app/features/boa/domain/boa_models.dart';
import 'package:infant_hearing_app/features/questionnaire/models/questionnaire_data.dart';
import 'package:infant_hearing_app/features/questionnaire/models/questionnaire_models.dart';
import 'package:infant_hearing_app/features/questionnaire/services/questionnaire_report_service.dart';
import 'package:infant_hearing_app/features/boa/services/boa_report_service.dart';
import 'package:infant_hearing_app/features/records/services/screening_report_archive.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records uploads instead of talking to Firebase.
class FakeUploader implements ScreeningMediaUploader {
  final calls = <String>[];
  bool failPdf = false;

  /// Screenings whose link cannot be saved (attachScreeningMedia throws).
  final attachFails = <String>{};

  @override
  Future<UploadResult> uploadScreeningMedia(String screeningId, {String? videoPath, Uint8List? pdfBytes}) async {
    if (pdfBytes != null) {
      calls.add('pdf:$screeningId');
      return failPdf ? const UploadResult(pdfError: 'offline') : UploadResult(pdfUrl: 'https://files/$screeningId.pdf');
    }
    calls.add('video:$screeningId');
    return UploadResult(videoUrl: 'https://files/$screeningId.mp4');
  }

  @override
  Future<void> attachScreeningMedia(String screeningId, {String? videoUrl, String? pdfUrl}) async {
    calls.add('attach:$screeningId:${pdfUrl != null ? 'pdf' : 'video'}');
    if (attachFails.contains(screeningId)) throw StateError('permission-denied');
  }
}

Child _child({String id = 'c1'}) => Child(
      childId: id,
      childCode: 'BSV-MH-2606-ABC123',
      name: 'बेबी आशा', // Devanagari name — needs the bundled Noto fonts
      dob: DateTime(2026, 2, 10),
      gender: 'F',
      parentName: 'Parent',
      parentPhone: '9876543210',
      createdBy: 'asha1',
    );

Screening _questionnaire({String id = 'a1b2c3d4-0000-4000-8000-000000000001', String? pdfUrl}) => Screening(
      screeningId: id,
      childId: 'c1',
      conductedBy: 'asha1',
      type: 'q',
      result: 'monitor',
      date: DateTime(2026, 5, 20, 10, 30),
      qAnswers: const {'s1_q1': 'AnswerValue.yes', 's2_q3': 'AnswerValue.no', 's2_q4': 'AnswerValue.partial'},
      qScore: 3,
      qRiskPct: 41.7,
      qAgeMonths: 3,
      pdfUrl: pdfUrl,
    );

Screening _boa() => Screening(
      screeningId: 'ffeeddcc-1111-4111-8111-000000000002',
      childId: 'c1',
      conductedBy: 'asha1',
      type: 'boa',
      result: 'refer',
      date: DateTime(2026, 6, 1, 9),
      boaOutcome: 'suspectedHearingLoss',
      boaTrials: const [
        BoaTrialData(dbLevel: 70, freqHz: 1000, response: 'n', isCatch: false, aiConf: 0.81, aiType: 'none',
            latencyMs: 0, aiVerdict: 'n', videoOffsetMs: 12000),
        BoaTrialData(dbLevel: 90, freqHz: 1000, response: 'y', isCatch: false, aiConf: 0.74, aiType: 'startle',
            latencyMs: 640, aiVerdict: 'y', videoOffsetMs: 31000),
        BoaTrialData(dbLevel: 0, freqHz: 1000, response: 'n', isCatch: true, aiConf: 0.1, aiType: 'none',
            latencyMs: 0),
        // The "ba ba ba" voice after no reaction to the tone, answered by the camera.
        BoaTrialData(dbLevel: 90, freqHz: 0, response: 'n', isCatch: false, aiConf: 0.7, aiType: 'none',
            latencyMs: 0, aiVerdict: 'n', videoOffsetMs: 45000, stimulus: 'v', decidedBy: 'a'),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late FakeUploader uploader;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('reports_test');
    uploader = FakeUploader();
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  MediaUploadQueue queue({bool online = true}) =>
      MediaUploadQueue(uploader, isOnline: () async => online, reportsDir: () async => tmp);

  group('report inputs', () {
    test('report number is short, stable and typed', () {
      expect(reportNumber('q', 'a1b2c3d4-0000-4000-8000-000000000001'), 'Q-A1B2C3D4');
      expect(reportNumber('boa', 'ffeeddcc-1111'), 'BOA-FFEEDDCC');
    });

    test('age in whole months at a date', () {
      expect(monthsBetween(DateTime(2026, 2, 10), DateTime(2026, 5, 20)), 3);
      expect(monthsBetween(DateTime(2026, 2, 10), DateTime(2026, 5, 9)), 2);
      expect(monthsBetween(DateTime(2026, 2, 10), DateTime(2026, 1, 1)), 0);
    });

    test('stored answers are parsed', () {
      expect(parseStoredAnswer('AnswerValue.partial'), AnswerValue.partial);
      expect(parseStoredAnswer('no'), AnswerValue.no);
      expect(parseStoredAnswer('garbage'), AnswerValue.unanswered);
    });

    test('sections follow the age band when the answers match it', () {
      final answers = {'s2_q3': AnswerValue.no, 's2_q4': AnswerValue.yes};
      final ids = ScreeningReportArchive.sectionsForRecord(3, answers)
          .firstWhere((s) => s.index == 2)
          .questions
          .map((q) => q.id);
      final expected = QuestionnaireData.getSections(babyAgeMonths: 3)
          .firstWhere((s) => s.index == 2)
          .questions
          .map((q) => q.id);
      expect(ids, expected);
    });

    test('an older record shows the questions that were actually answered', () {
      // Older app versions asked a 14-month-old the newborn questions.
      final answers = {'s2_q1': AnswerValue.yes, 's2_q2': AnswerValue.no};
      final ids = ScreeningReportArchive.sectionsForRecord(14, answers)
          .firstWhere((s) => s.index == 2)
          .questions
          .map((q) => q.id)
          .toList();
      expect(ids, ['s2_q1', 's2_q2']);
    });

    test('a record made before the JCIH questions shows the old questions and score', () {
      // Older versions asked "born at term?" (Yes = healthy) and "unaware of
      // sounds out of sight?"; those records must not be read with the new
      // questions that replaced them.
      final answers = {
        's0_q1': AnswerValue.yes, // born at term — healthy
        's0_q2': AnswerValue.yes,
        's0_q3': AnswerValue.no, // delivery had complications — concern
        's3_q1': AnswerValue.partial, // old "partly" answer — half a point
      };
      final sections = ScreeningReportArchive.sectionsForRecord(3, answers);
      final s0 = sections.firstWhere((s) => s.index == 0);
      expect(s0.questions.map((q) => q.id), ['s0_q1', 's0_q2', 's0_q3']);
      expect(s0.questions.first.text['en'], contains('born at term'));
      final s3 = sections.firstWhere((s) => s.index == 3);
      expect(s3.questions.map((q) => q.id), ['s3_q1']);
      final score = scoreAnswers(sections, answers);
      expect(score.sectionScores[0], closeTo(100 / 3, 1e-9)); // only the delivery answer
      expect(score.sectionScores[3], 50);
    });

    test('BOA trials are rebuilt with every field the report prints', () {
      final trials = ScreeningReportArchive.trialsFromRecord(_boa());
      expect(trials, hasLength(4));
      expect(trials[0].dbLevel, BoaDbLevel.db70);
      expect(trials[0].frequency, BoaFrequency.freq1kHz);
      expect(trials[0].decidedBy, BoaDecider.observer, reason: 'older records were all decided by a person');
      expect(trials[3].frequency, BoaFrequency.voice);
      expect(trials[3].decidedBy, BoaDecider.app);
      expect(trials[0].response, BoaResponse.noResponse);
      expect(trials[0].analysis!.verdict, BoaAiVerdict.noResponse);
      expect(trials[0].analysis!.latencyMs, isNull);
      expect(trials[0].videoOffsetMs, 12000);
      expect(trials[1].dbLevel, BoaDbLevel.db90);
      expect(trials[1].response, BoaResponse.responseDetected);
      expect(trials[1].analysis!.responseType, BoaResponseType.startle);
      expect(trials[1].analysis!.latencyMs, 640);
      expect(trials[1].analysis!.confidence, closeTo(0.74, 1e-9));
      expect(trials[2].isCatchTrial, isTrue);
      expect(trials[2].analysis, isNull, reason: 'no AI verdict stored for this trial');
      expect(ScreeningReportArchive.boaOutcomeOf(_boa()), BoaOutcome.suspectedHearingLoss);
    });
  });

  group('stored PDF', () {
    test('the Noto fonts are bundled, so reports work offline', () async {
      expect(await PdfGoogleFonts.notoSansRegular(), isA<pw.TtfFont>());
      expect(await PdfGoogleFonts.notoSansBold(), isA<pw.TtfFont>());
      expect(await PdfGoogleFonts.notoSansDevanagariRegular(), isA<pw.TtfFont>());
      expect(await PdfGoogleFonts.notoSansKannadaRegular(), isA<pw.TtfFont>());
    });

    test('questionnaire and BOA reports are built from the saved record', () async {
      final archive = ScreeningReportArchive(queue: queue(), screeningsByUser: (_) => const Stream.empty());
      for (final s in [_questionnaire(), _boa()]) {
        final bytes = await archive.buildPdf(s, child: _child());
        expect(bytes.length, greaterThan(2000));
        expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
      }
    });

    test('a just-saved screening is queued and uploaded', () async {
      final q = queue();
      final archive = ScreeningReportArchive(queue: q, screeningsByUser: (_) => const Stream.empty());
      final s = _questionnaire();
      await archive.archive(s, child: _child());
      await q.processPending(); // completes any run started by archive()
      expect(uploader.calls, containsAllInOrder(['pdf:${s.screeningId}', 'attach:${s.screeningId}:pdf']));
      expect(await q.pending(), isEmpty);
    });

    test('backfill queues reports only for screenings that have none', () async {
      final q = queue(online: false); // keep them in the queue so we can look
      final withPdf = _questionnaire(id: '11111111-aaaa-4aaa-8aaa-000000000001', pdfUrl: 'https://files/x.pdf');
      final without = _questionnaire(id: '22222222-bbbb-4bbb-8bbb-000000000002');
      final archive = ScreeningReportArchive(
        queue: q,
        screeningsByUser: (_) => Stream.value([withPdf, without, _boa()]),
      );
      await archive.backfill(uid: 'asha1', childById: (id) => id == 'c1' ? _child() : null, startDelay: Duration.zero);
      final ids = (await q.pending()).map((e) => e.screeningId).toSet();
      expect(ids, {without.screeningId, _boa().screeningId});
      // Runs once per user per app start.
      await archive.backfill(uid: 'asha1', childById: (_) => _child(), startDelay: Duration.zero);
      expect((await q.pending()).length, 2);
    });
  });

  group('upload queue', () {
    test('queuing the report keeps a pending session video', () async {
      final q = queue(online: false);
      final video = File('${tmp.path}/session.mp4')..writeAsBytesSync([1, 2, 3]);
      await q.enqueue(screeningId: 's1', videoPath: video.path);
      await q.enqueue(screeningId: 's1', pdfBytes: Uint8List.fromList(utf8.encode('%PDF-test')));
      final items = await q.pending();
      expect(items, hasLength(1));
      expect(items.single.videoPath, video.path);
      expect(items.single.pdfPath, isNotNull);
    });

    test('the PDF is uploaded before the video, then both are cleared', () async {
      final q = queue();
      final video = File('${tmp.path}/session.mp4')..writeAsBytesSync([1, 2, 3]);
      await q.enqueue(
          screeningId: 's1', videoPath: video.path, pdfBytes: Uint8List.fromList(utf8.encode('%PDF-test')));
      await q.processPending();
      expect(uploader.calls, ['pdf:s1', 'attach:s1:pdf', 'video:s1', 'attach:s1:video']);
      expect(await q.pending(), isEmpty);
    });

    test('nothing is uploaded offline; a failed PDF stays queued', () async {
      final offline = queue(online: false);
      await offline.enqueue(screeningId: 's1', pdfBytes: Uint8List.fromList(utf8.encode('%PDF-test')));
      await offline.processPending();
      expect(uploader.calls, isEmpty);

      uploader.failPdf = true;
      final online = queue();
      await online.processPending();
      expect(uploader.calls, ['pdf:s1']);
      expect((await online.pending()).single.pdfPath, isNotNull);
    });

    test('a screening that fails does not hold up the ones queued after it', () async {
      final q = queue();
      await q.enqueue(screeningId: 's1', pdfBytes: Uint8List.fromList(utf8.encode('%PDF-1')));
      await q.enqueue(screeningId: 's2', pdfBytes: Uint8List.fromList(utf8.encode('%PDF-2')));
      uploader.attachFails.add('s1');
      await q.processPending();
      expect(uploader.calls, ['pdf:s1', 'attach:s1:pdf', 'pdf:s2', 'attach:s2:pdf']);
      // s2 is done; s1 keeps its report for the next try.
      final left = await q.pending();
      expect(left.map((e) => e.screeningId), ['s1']);
      expect(left.single.pdfPath, isNotNull);
      expect(left.single.attempts, 1);
    });
  });

  group('report text', () {
    test('every character in every report, in all 4 languages, can be drawn', () async {
      // Every question of every age band, answered.
      final allIds = <String>{
        for (var a = 0; a <= 12; a++)
          for (final sec in QuestionnaireData.getSections(babyAgeMonths: a))
            for (final q in sec.questions) q.id,
      };
      final answers = {for (final id in allIds) id: AnswerValue.yes};
      final sections = ScreeningReportArchive.sectionsForRecord(3, answers);
      final trials = ScreeningReportArchive.trialsFromRecord(_boa());
      final names = {'en': 'Baby Asha', 'hi': 'बेबी आशा', 'kn': 'ಮಗು ಆಶಾ', 'mr': 'बाळ आशा'};

      final missing = <String>[];
      await runZoned(
        () async {
          for (final lang in ['en', 'hi', 'kn', 'mr']) {
            final l10n = AppLocalizations(Locale(lang));
            await l10n.load();
            for (final r in RiskResult.values) {
              await QuestionnaireReportService().generateReportBytes(
                reportType: ReportType.clinical,
                babyName: names[lang]!,
                age: '3',
                screeningId: 'Q-TEST',
                result: ScoringResult(totalScore: 1, maxScore: 2, riskPercentage: 50, result: r, sectionScores: const {}),
                sections: sections,
                answers: answers,
                langCode: lang,
                l10n: l10n,
                childCode: 'BSV-MH-2606-ABC123',
              );
            }
            for (final o in BoaOutcome.values) {
              await BoaReportService().generateReportBytes(
                reportType: BoaReportType.clinical,
                babyName: names[lang]!,
                age: '3',
                screeningId: 'BOA-TEST',
                outcome: o,
                trials: trials,
                l10n: l10n,
                childCode: 'BSV-MH-2606-ABC123',
              );
            }
          }
        },
        zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) {
          if (line.contains('Unable to find a font')) missing.add(line);
        }),
      );
      expect(missing.toSet(), isEmpty);
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
