import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../domain/boa_models.dart';

/// BOA stimulus playback (3-second tone or voice at 45 / 70 / 90 dB).
///
/// WHY IT IS BUILT THIS WAY — the earlier version was silent on phones:
/// 1. It switched ONE low-latency (Android SoundPool) player between six
///    files. On a switch the player reused a stale "loaded" flag and then
///    waited for a "loaded" event that never came, so nothing played.
/// 2. It asked Android for exclusive audio focus. When focus was not
///    granted, the audio library silently never started playback.
///
/// Now every sound file has its OWN player (standard Android MediaPlayer),
/// loaded once; no audio focus is requested; and after starting, the
/// playback position is checked so a silent failure is reported instead of
/// being mistaken for "the baby did not react".
class BoaAudioService {
  final Map<String, AudioPlayer> _players = {};
  AudioPlayer? _current;
  Future<void>? _loading;
  bool _disposed = false;

  /// Stimulus duration per JNMC protocol: 3 seconds.
  static const Duration stimulusDuration = Duration(seconds: 3);

  static const String _tone45 = 'audio/boa_45db.wav'; // relative to assets/
  static const String _tone70 = 'audio/boa_70db.wav';
  static const String _tone90 = 'audio/boa_90db.wav';
  // Spoken "ba ba ba": same 3 s and the same level steps as the tones
  // (made by tool/make_voice_stimuli.py).
  static const String _voice45 = 'audio/boa_voice_45db.wav';
  static const String _voice70 = 'audio/boa_voice_70db.wav';
  static const String _voice90 = 'audio/boa_voice_90db.wav';

  /// The sound file (relative to assets/) for a stimulus and level.
  static String assetFor(BoaFrequency frequency, BoaDbLevel level) {
    final voice = frequency == BoaFrequency.voice;
    switch (level) {
      case BoaDbLevel.db45: return voice ? _voice45 : _tone45;
      case BoaDbLevel.db70: return voice ? _voice70 : _tone70;
      case BoaDbLevel.db90: return voice ? _voice90 : _tone90;
    }
  }

  static final AudioContext _audioContext = AudioContext(
    android: const AudioContextAndroid(
      usageType: AndroidUsageType.media,       // the media volume (set to max during the test)
      contentType: AndroidContentType.music,
      audioFocus: AndroidAudioFocus.none,      // never wait for (or lose) audio focus
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
  );

  /// Loads all six sounds once (safe to call again; later calls wait for it).
  Future<void> preloadAssets() => _loading ??= _loadAll();

  Future<void> _loadAll() async {
    for (final f in const [BoaFrequency.freq1kHz, BoaFrequency.voice]) {
      for (final l in BoaDbLevel.values) {
        await _load(assetFor(f, l));
      }
    }
  }

  Future<AudioPlayer?> _load(String path) async {
    final existing = _players[path];
    if (existing != null) return existing;
    if (_disposed) return null;
    final p = AudioPlayer();
    try {
      await p.setAudioContext(_audioContext);
      await p.setReleaseMode(ReleaseMode.stop); // keeps the file loaded after playing
      await p.setVolume(1.0);
      await p.setSource(AssetSource(path));
      _players[path] = p;
      return p;
    } catch (e) {
      debugPrint('[BoaAudio] could not load $path: $e');
      await p.dispose();
      return null;
    }
  }

  /// Plays the stimulus for [dbLevel]: the warble tone, or the voice when
  /// [frequency] is [BoaFrequency.voice]. Completes when the 3 s are over.
  ///
  /// [onStarted] fires as soon as playback starts, to timestamp the stimulus
  /// onset. Returns false if the phone did not play the sound.
  Future<bool> playStimulus(BoaFrequency frequency, BoaDbLevel dbLevel,
      {void Function()? onStarted}) async {
    if (_disposed) return false;
    await preloadAssets();
    await stop();
    final path = assetFor(frequency, dbLevel);
    final p = _players[path] ?? await _load(path);
    if (p == null || _disposed) return false;

    final done = Completer<void>();
    final sub = p.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      _current = p;
      await p.seek(Duration.zero);
      await p.resume();
      onStarted?.call();

      if (!await _isAdvancing(p)) {
        // One retry: some phones need a second start after waking the output.
        await p.stop();
        await p.resume();
        onStarted?.call();
        if (!await _isAdvancing(p)) {
          debugPrint('[BoaAudio] ✗ $path did not start playing');
          return false;
        }
      }
      debugPrint('[BoaAudio] ▶ playing ${dbLevel.label} ${frequency.label}');
      await done.future.timeout(stimulusDuration + const Duration(milliseconds: 700),
          onTimeout: () {});
      return true;
    } catch (e) {
      debugPrint('[BoaAudio] ✗ play error for $path: $e');
      return false;
    } finally {
      await sub.cancel();
      if (identical(_current, p)) {
        try {
          await p.stop();
        } catch (_) {}
        _current = null;
      }
    }
  }

  /// True when the playback position moves within a short time — the only
  /// reliable sign that sound is really coming out.
  Future<bool> _isAdvancing(AudioPlayer p) async {
    for (var i = 0; i < 8; i++) {
      await Future.delayed(const Duration(milliseconds: 60));
      final pos = await p.getCurrentPosition();
      if (pos != null && pos > const Duration(milliseconds: 20)) return true;
    }
    return false;
  }

  /// Immediately stops the sound. Safe to call from dispose().
  Future<void> stop() async {
    final p = _current;
    _current = null;
    if (p == null) return;
    try {
      await p.stop();
    } catch (e) {
      debugPrint('[BoaAudio] stop error (non-fatal): $e');
    }
  }

  /// Must be called when the BOA screen is disposed.
  Future<void> dispose() async {
    _disposed = true;
    await stop();
    for (final p in _players.values) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _players.clear();
  }
}
