import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum SttStatus { idle, listening, done, error, unavailable }

/// Voice input for the chatbot.
///
/// Speech recognition is set up on the first tap of the mic, because setting
/// it up makes Android ask for the microphone. Never call [initialize] at app
/// launch: the question would appear before the first screen with no reason
/// given, and a "Don't allow" there switched voice input off.
class SpeechService extends ChangeNotifier {
  SpeechService({SpeechToText? speechToText}) : _stt = speechToText ?? SpeechToText();

  final SpeechToText _stt;

  SttStatus _status = SttStatus.idle;
  String _lastWords = '';
  String _errorMessage = '';
  bool _ready = false;
  bool _unsupported = false;
  Future<bool>? _settingUp;

  SttStatus get status => _status;
  String get lastWords => _lastWords;
  String get errorMessage => _errorMessage;

  /// Whether to show the mic button: true until the phone turns out to have
  /// no speech recognition at all. A refused microphone keeps the button, so
  /// the user can try again.
  bool get isAvailable => !_unsupported;
  bool get isListening => _status == SttStatus.listening;

  // ── Init ─────────────────────────────────────────────────────────────────
  /// Sets up speech recognition (the first time, Android asks for the
  /// microphone). Returns whether voice input can be used now. Calls made
  /// while one is running share it, so a double tap asks only once.
  Future<bool> initialize() {
    if (_ready) return Future.value(true);
    return _settingUp ??= _setUp().whenComplete(() => _settingUp = null);
  }

  Future<bool> _setUp() async {
    try {
      _ready = await _stt.initialize(
        onError: _onError,
        onStatus: _onStatus,
        debugLogging: kDebugMode,
      );
      if (!_ready) {
        _status = SttStatus.unavailable;
        _errorMessage = 'Microphone permission not given.';
      }
    } on PlatformException catch (e) {
      _ready = false;
      // Only a missing recogniser is permanent; anything else may work next time.
      if (e.code == 'recognizerNotAvailable') _unsupported = true;
      _status = SttStatus.unavailable;
      _errorMessage = e.message ?? e.code;
    } catch (e) {
      _ready = false;
      _status = SttStatus.unavailable;
      _errorMessage = e.toString();
    }
    notifyListeners();
    return _ready;
  }

  // ── Listen ───────────────────────────────────────────────────────────────
  /// Starts listening, setting speech up first if needed. Returns false when
  /// voice input can't be used (microphone refused or no speech recognition).
  Future<bool> startListening({
    required String sttLocale,
    required void Function(String words, bool isFinal) onResult,
    Duration listenFor = const Duration(seconds: 30),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (!await initialize()) return false;
    if (_stt.isListening) await stopListening();

    _lastWords = '';
    _status = SttStatus.listening;
    notifyListeners();

    final resolved = await _resolveLocale(sttLocale);

    await _stt.listen(
      onResult: (SpeechRecognitionResult result) {
        _lastWords = result.recognizedWords;
        if (result.finalResult) _status = SttStatus.done;
        notifyListeners();
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: SpeechListenOptions(
        localeId: resolved,
        listenFor: listenFor,
        pauseFor: pauseFor,
        partialResults: true,
      ),
    );
    return true;
  }

  Future<void> stopListening() async {
    await _stt.stop();
    _status = SttStatus.idle;
    notifyListeners();
  }

  Future<void> cancelListening() async {
    await _stt.cancel();
    _status = SttStatus.idle;
    _lastWords = '';
    notifyListeners();
  }

  // ── Locale resolution ────────────────────────────────────────────────────
  Future<String> _resolveLocale(String requested) async {
    try {
      final locales = await _stt.locales();
      final exact = locales.any(
        (l) => l.localeId.toLowerCase() == requested.toLowerCase(),
      );
      if (exact) return requested;

      final lang = requested.split('_').first.toLowerCase();
      final partial = locales.firstWhere(
        (l) => l.localeId.toLowerCase().startsWith(lang),
        orElse: () => locales.firstWhere(
          (l) => l.localeId.startsWith('en'),
          orElse: () => locales.first,
        ),
      );
      return partial.localeId;
    } catch (_) {
      return 'en_IN';
    }
  }

  // ── Callbacks ─────────────────────────────────────────────────────────────
  void _onError(SpeechRecognitionError error) {
    _status = SttStatus.error;
    _errorMessage = error.errorMsg;
    notifyListeners();
  }

  void _onStatus(String status) {
    if ((status == 'done' || status == 'notListening') &&
        _status == SttStatus.listening) {
      _status = SttStatus.idle;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _stt.cancel();
    super.dispose();
  }
}
