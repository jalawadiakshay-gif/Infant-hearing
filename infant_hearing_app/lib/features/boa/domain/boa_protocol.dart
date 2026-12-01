import 'boa_models.dart';

/// The latest answers at one level, to the tone and to the voice.
class BoaLevelSummary {
  /// Latest answer to the warble tone at this level (null: not played yet).
  final BoaResponse? tone;

  /// Latest answer to the voice ("ba ba ba") at this level (null: not played).
  final BoaResponse? voice;

  const BoaLevelSummary({this.tone, this.voice});

  static const empty = BoaLevelSummary();

  bool get tested => tone != null || voice != null;

  /// The baby reacted to the tone or to the voice.
  bool get heard => tone == BoaResponse.responseDetected || voice == BoaResponse.responseDetected;

  /// No reaction to the tone AND none to the voice.
  bool get notHeard => tone == BoaResponse.noResponse && voice == BoaResponse.noResponse;

  /// The tone got no reaction and the voice was not played yet.
  bool get voiceNext => !heard && tone == BoaResponse.noResponse && voice == null;

  /// The answer is still open (played, but neither heard nor not heard).
  bool get open => tested && !heard && !notHeard;
}

/// The BOA levels and how the result follows from them (JNMC: 70 dB HL, then
/// 45 dB if heard or 90 dB if not). The person presses each level's button;
/// the app suggests what to play next:
///
/// * Every level starts with the 3-second warble tone.
/// * No reaction to the tone → the 3-second voice ("ba ba ba") at the same level.
/// * A reaction to either sound means the level is heard.
///
/// | level | heard (tone or voice) | not heard (tone and voice) |
/// |-------|-----------------------|----------------------------|
/// | 70 dB | → 45 dB               | → 90 dB                    |
/// | 45 dB | Pass (favourable)     | Monitor                    |
/// | 90 dB | Monitor               | Refer (suspected loss)     |
class BoaProtocol {
  BoaProtocol._();

  /// The tone every level starts with.
  static const BoaFrequency tone = BoaFrequency.freq1kHz;

  /// Latest answer per level and sound (silent check trials are ignored).
  static Map<BoaDbLevel, BoaLevelSummary> summarize(List<BoaTrial> trials) {
    final out = {for (final l in BoaDbLevel.values) l: BoaLevelSummary.empty};
    for (final t in trials) {
      if (t.isCatchTrial) continue;
      final s = out[t.dbLevel]!;
      out[t.dbLevel] = t.frequency == BoaFrequency.voice
          ? BoaLevelSummary(tone: s.tone, voice: t.response)
          : BoaLevelSummary(tone: t.response, voice: s.voice);
    }
    return out;
  }

  /// The result, as soon as the answers decide it (null: play more sounds).
  static BoaOutcome? outcome(Map<BoaDbLevel, BoaLevelSummary> s) {
    BoaLevelSummary at(BoaDbLevel l) => s[l] ?? BoaLevelSummary.empty;
    if (at(BoaDbLevel.db45).heard) return BoaOutcome.favorableHearingResponse;
    if (at(BoaDbLevel.db70).heard) {
      return at(BoaDbLevel.db45).notHeard ? BoaOutcome.monitor : null;
    }
    if (at(BoaDbLevel.db90).heard) {
      return at(BoaDbLevel.db70).notHeard ? BoaOutcome.monitor : null;
    }
    if (at(BoaDbLevel.db90).notHeard) return BoaOutcome.suspectedHearingLoss;
    return null;
  }

  /// What to play next (level and sound), or null when the result is ready.
  static (BoaDbLevel, BoaFrequency)? next(Map<BoaDbLevel, BoaLevelSummary> s) {
    if (outcome(s) != null) return null;
    BoaLevelSummary at(BoaDbLevel l) => s[l] ?? BoaLevelSummary.empty;
    const order = [BoaDbLevel.db70, BoaDbLevel.db45, BoaDbLevel.db90];

    // No reaction to the tone: the voice at the same level.
    for (final l in order) {
      if (at(l).voiceNext) return (l, BoaFrequency.voice);
    }
    // "Not sure" answers: play that sound again.
    for (final l in order) {
      final a = at(l);
      if (a.heard) continue;
      if (a.tone == BoaResponse.uncertain) return (l, tone);
      if (a.voice == BoaResponse.uncertain) return (l, BoaFrequency.voice);
      if (a.voice == BoaResponse.noResponse && a.tone == null) return (l, tone);
    }

    final s70 = at(BoaDbLevel.db70);
    if (!s70.tested) return (BoaDbLevel.db70, tone);
    if (s70.heard) return (BoaDbLevel.db45, tone);
    return (BoaDbLevel.db90, tone);
  }
}
