import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/features/chatbot/services/speech_service.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Voice input must not ask for the microphone at app launch (that question
/// blocked the first screen), and a refused microphone must not remove the
/// chatbot's mic button — the user can tap it again.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];
  late bool Function() answerInitialize; // may throw a PlatformException

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'initialize' ? answerInitialize() : null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  SpeechService newService() => SpeechService(speechToText: SpeechToText.withMethodChannel());

  test('creating the service does not touch the microphone', () async {
    final speech = newService();
    await speech.stopListening(); // the chatbot stops it when closed
    expect(calls, isEmpty);
    expect(speech.isAvailable, isTrue, reason: 'mic button shown until a tap proves otherwise');
  });

  test('microphone refused: no listening, mic stays, the next tap asks again', () async {
    answerInitialize = () => false;
    final speech = newService();
    final started = await speech.startListening(sttLocale: 'en_IN', onResult: (words, isFinal) {});
    expect(started, isFalse);
    expect(calls, isNot(contains('listen')));
    expect(speech.isAvailable, isTrue);
    expect(await speech.initialize(), isFalse);
    expect(calls.where((m) => m == 'initialize'), hasLength(2));
  });

  test('phone without speech recognition: mic is hidden', () async {
    answerInitialize = () => throw PlatformException(code: 'recognizerNotAvailable');
    final speech = newService();
    expect(await speech.initialize(), isFalse);
    expect(speech.isAvailable, isFalse);
  });

  test('another plugin error does not hide the mic', () async {
    answerInitialize = () => throw PlatformException(code: 'multipleRequests');
    final speech = newService();
    expect(await speech.initialize(), isFalse);
    expect(speech.isAvailable, isTrue);
  });

  test('a double tap sets speech up once; afterwards it is ready', () async {
    answerInitialize = () => true;
    final speech = newService();
    expect(await Future.wait([speech.initialize(), speech.initialize()]), [true, true]);
    expect(await speech.initialize(), isTrue);
    expect(calls.where((m) => m == 'initialize'), hasLength(1));
  });
}
