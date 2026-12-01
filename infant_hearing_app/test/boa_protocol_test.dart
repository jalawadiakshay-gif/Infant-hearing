import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/features/boa/domain/boa_models.dart';
import 'package:infant_hearing_app/features/boa/domain/boa_protocol.dart';
import 'package:infant_hearing_app/features/boa/services/boa_audio_service.dart';

const tone = BoaFrequency.freq1kHz;
const voice = BoaFrequency.voice;

BoaTrial _trial(BoaDbLevel level, BoaFrequency sound, BoaResponse r) =>
    BoaTrial(dbLevel: level, frequency: sound, response: r, timestamp: DateTime(2026));

const yes = BoaResponse.responseDetected;
const no = BoaResponse.noResponse;
const unsure = BoaResponse.uncertain;

/// Follows the app's suggestion each time, with the baby's reactions in
/// order; returns the sounds played and the result.
(List<String>, BoaOutcome?) _walk(List<bool> reactions) {
  final trials = <BoaTrial>[];
  final played = <String>[];
  for (final heard in reactions) {
    final next = BoaProtocol.next(BoaProtocol.summarize(trials));
    if (next == null) break;
    played.add('${next.$1.value} ${next.$2 == voice ? 'voice' : 'tone'}');
    trials.add(_trial(next.$1, next.$2, heard ? yes : no));
  }
  return (played, BoaProtocol.outcome(BoaProtocol.summarize(trials)));
}

/// Peak and length of a 16-bit mono WAV asset.
({double seconds, int rate, int channels, double peakDbfs}) _wav(String asset) {
  final b = File('assets/$asset').readAsBytesSync();
  final d = ByteData.sublistView(b);
  expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF');
  final channels = d.getUint16(22, Endian.little);
  final rate = d.getUint32(24, Endian.little);
  final bits = d.getUint16(34, Endian.little);
  expect(bits, 16);
  final size = d.getUint32(40, Endian.little);
  var peak = 1;
  for (var i = 44; i + 1 < 44 + size; i += 2) {
    peak = max(peak, d.getInt16(i, Endian.little).abs());
  }
  return (
    seconds: size / (rate * channels * 2),
    rate: rate,
    channels: channels,
    peakDbfs: 20 * log(peak / 32767) / ln10,
  );
}

void main() {
  group('levels pressed by the person: tone first, the voice if no reaction', () {
    BoaOutcome? outcomeOf(List<BoaTrial> t) => BoaProtocol.outcome(BoaProtocol.summarize(t));
    (BoaDbLevel, BoaFrequency)? nextOf(List<BoaTrial> t) => BoaProtocol.next(BoaProtocol.summarize(t));

    test('the result follows from the answers', () {
      const db70 = BoaDbLevel.db70, db45 = BoaDbLevel.db45, db90 = BoaDbLevel.db90;
      expect(outcomeOf([]), isNull);
      // A reaction at 45 dB (tone or voice) is a pass, whatever else happened.
      expect(outcomeOf([_trial(db45, tone, yes)]), BoaOutcome.favorableHearingResponse);
      expect(outcomeOf([_trial(db45, tone, no), _trial(db45, voice, yes)]), BoaOutcome.favorableHearingResponse);
      // 70 heard, 45 not heard to the tone AND the voice → monitor.
      expect(outcomeOf([_trial(db70, tone, yes), _trial(db45, tone, no)]), isNull);
      expect(outcomeOf([_trial(db70, tone, yes), _trial(db45, tone, no), _trial(db45, voice, no)]),
          BoaOutcome.monitor);
      // 70 not heard (tone and voice), 90 heard → monitor; 90 not heard → refer.
      final not70 = [_trial(db70, tone, no), _trial(db70, voice, no)];
      expect(outcomeOf(not70), isNull);
      expect(outcomeOf([...not70, _trial(db90, tone, yes)]), BoaOutcome.monitor);
      expect(outcomeOf([...not70, _trial(db90, tone, no)]), isNull);
      expect(outcomeOf([...not70, _trial(db90, tone, no), _trial(db90, voice, no)]),
          BoaOutcome.suspectedHearingLoss);
      // Heard at 90 but 70 not played yet: not decided.
      expect(outcomeOf([_trial(db90, tone, yes)]), isNull);
    });

    test('the latest answer to a sound counts (a repeat or a correction replaces it)', () {
      const db45 = BoaDbLevel.db45;
      expect(outcomeOf([_trial(db45, tone, yes), _trial(db45, tone, no)]), isNull);
      expect(outcomeOf([_trial(db45, tone, no), _trial(db45, tone, yes)]), BoaOutcome.favorableHearingResponse);
    });

    test('the suggested next sound', () {
      const db70 = BoaDbLevel.db70, db45 = BoaDbLevel.db45, db90 = BoaDbLevel.db90;
      expect(nextOf([]), (db70, tone));
      expect(nextOf([_trial(db70, tone, no)]), (db70, voice));
      expect(nextOf([_trial(db70, tone, yes)]), (db45, tone));
      expect(nextOf([_trial(db70, tone, no), _trial(db70, voice, no)]), (db90, tone));
      expect(nextOf([_trial(db70, tone, unsure)]), (db70, tone), reason: 'not sure: play it again');
      expect(nextOf([_trial(db90, tone, yes)]), (db70, tone), reason: '90 heard: 70 decides');
      expect(nextOf([_trial(db45, tone, yes)]), isNull, reason: 'result ready');
    });

    test('following the suggestions: whole tests', () {
      void expectWalk(List<bool> reactions, List<String> sounds, BoaOutcome outcome) {
        final (played, result) = _walk(reactions);
        expect(played, sounds);
        expect(result, outcome);
      }

      expectWalk([true, true], ['70 tone', '45 tone'], BoaOutcome.favorableHearingResponse);
      expectWalk([false, true, false, true], ['70 tone', '70 voice', '45 tone', '45 voice'],
          BoaOutcome.favorableHearingResponse);
      expectWalk([true, false, false], ['70 tone', '45 tone', '45 voice'], BoaOutcome.monitor);
      expectWalk([false, false, true], ['70 tone', '70 voice', '90 tone'], BoaOutcome.monitor);
      expectWalk([false, false, false, false], ['70 tone', '70 voice', '90 tone', '90 voice'],
          BoaOutcome.suspectedHearingLoss);
    });

    test('a reaction to the tone never asks for the voice', () {
      for (final level in BoaDbLevel.values) {
        final next = nextOf([_trial(level, tone, yes)]);
        expect(next == null || next.$2 == tone, isTrue, reason: '$level');
      }
    });
  });

  group('sound files', () {
    const levels = [BoaDbLevel.db90, BoaDbLevel.db70, BoaDbLevel.db45];

    for (final sound in [tone, voice]) {
      test('${sound.name}: 3 s, 44.1 kHz mono, exact 20 / 25 dB steps, no clipping', () {
        final files = {for (final l in levels) l: _wav(BoaAudioService.assetFor(sound, l))};
        for (final f in files.values) {
          expect(f.seconds, closeTo(3.0, 0.001));
          expect(f.rate, 44100);
          expect(f.channels, 1);
          expect(f.peakDbfs, lessThanOrEqualTo(0.0));
        }
        expect(files[BoaDbLevel.db90]!.peakDbfs - files[BoaDbLevel.db70]!.peakDbfs, closeTo(20, 0.2));
        expect(files[BoaDbLevel.db70]!.peakDbfs - files[BoaDbLevel.db45]!.peakDbfs, closeTo(25, 0.3));
      });
    }

    test('the voice and the tone are different files for every level', () {
      for (final l in levels) {
        expect(BoaAudioService.assetFor(voice, l), contains('voice'));
        expect(BoaAudioService.assetFor(tone, l), isNot(contains('voice')));
        expect(File('assets/${BoaAudioService.assetFor(voice, l)}').existsSync(), isTrue);
      }
    });
  });

  group('who decided, and which sound — saved with every trial', () {
    test('new fields round-trip; older records read as tone + person', () {
      const t = BoaTrialData(
        dbLevel: 70,
        freqHz: 0,
        response: 'y',
        isCatch: false,
        aiConf: 0.8,
        aiType: 'startle',
        latencyMs: 600,
        stimulus: 'v',
        decidedBy: 'a',
      );
      final back = BoaTrialData.fromMap(t.toMap());
      expect(back.isVoice, isTrue);
      expect(back.isAutomatic, isTrue);

      final old = BoaTrialData.fromMap({'db': 70, 'hz': 1000, 'r': 'n', 'c': false});
      expect(old.stimulus, 't');
      expect(old.decidedBy, 'o');
      expect(old.isVoice || old.isAutomatic, isFalse);
    });

    test('an automatic answer is not counted as the person agreeing with the AI', () {
      const analysis = BoaTrialAnalysis(
        verdict: BoaAiVerdict.response,
        responseType: BoaResponseType.bodyMovement,
        confidence: 0.8,
        peakZ: 6,
        peakActiveFraction: 0.1,
        artifactFraction: 0,
        baselineActivity: 0.02,
        reason: 'test',
      );
      BoaTrial trial(BoaDecider by, BoaResponse r) => BoaTrial(
            dbLevel: BoaDbLevel.db70,
            frequency: tone,
            response: r,
            timestamp: DateTime(2026),
            analysis: analysis,
            decidedBy: by,
          );
      expect(trial(BoaDecider.app, BoaResponse.responseDetected).aiAgrees, isNull);
      expect(trial(BoaDecider.observer, BoaResponse.responseDetected).aiAgrees, isTrue);
      expect(trial(BoaDecider.observer, BoaResponse.noResponse).aiAgrees, isFalse);
      expect(BoaDecider.fromCode(BoaDecider.app.code), BoaDecider.app);
      expect(BoaDecider.fromCode(null), BoaDecider.observer);
    });
  });
}
