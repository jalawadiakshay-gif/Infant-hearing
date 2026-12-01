import 'package:flutter/foundation.dart';
import 'package:infant_hearing_app/core/constants/app_language.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_engine.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_message.dart';

/// The baby-health assistant's conversation.
///
/// Answers come from the offline [ChatEngine]: they work without internet,
/// nothing the parent types leaves the phone, and only baby hearing, baby
/// health and hospital questions are answered.
class ChatbotProvider extends ChangeNotifier {
  ChatbotProvider({ChatEngine? engine, this.replyDelay = const Duration(milliseconds: 400)})
      : engine = engine ?? ChatEngine();

  final ChatEngine engine;

  /// A short pause before an answer appears, so the parent notices it.
  final Duration replyDelay;

  final List<ChatMessage> _messages = [];
  bool _loading = false;
  bool _disposed = false;
  AppLanguage _language = AppLanguage.english;
  int _seq = 0;

  /// Bumped by [clearHistory] so an answer still on its way is dropped.
  int _generation = 0;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isLoading => _loading;
  AppLanguage get language => _language;

  void setLanguage(AppLanguage lang) => _language = lang;

  /// Answers a typed or spoken question. Null when the text is empty or an
  /// answer is still coming.
  Future<ChatMessage?> sendMessage(String text) async {
    final question = text.trim();
    if (question.isEmpty || _loading) return null;
    final lang = _language.code;
    final previous = _lastAnswerTopic;
    _add(MessageRole.user, question, lang);
    return _respond(lang, () => engine.reply(question, lang, previousTopic: previous));
  }

  /// Answers a topic the parent tapped; the topic title is shown as their question.
  Future<ChatMessage?> askTopic(String topicId) async {
    if (_loading || engine.topic(topicId) == null) return null;
    final lang = _language.code;
    _add(MessageRole.user, engine.titleOf(topicId, lang), lang);
    return _respond(lang, () => engine.answerTopic(topicId, lang));
  }

  void clearHistory() {
    _generation++;
    _messages.clear();
    _loading = false;
    notifyListeners();
  }

  Future<ChatMessage?> _respond(String lang, ChatReply Function() answer) async {
    final generation = _generation;
    _loading = true;
    notifyListeners();
    if (replyDelay > Duration.zero) await Future<void>.delayed(replyDelay);
    if (_disposed || generation != _generation) return null;

    final reply = answer();
    final message = ChatMessage(
      id: 'm${++_seq}',
      role: MessageRole.assistant,
      content: reply.text,
      timestamp: DateTime.now(),
      languageCode: lang,
      kind: reply.kind,
      topicId: reply.topicId,
      suggestions: reply.suggestions,
    );
    _messages.add(message);
    _loading = false;
    notifyListeners();
    return message;
  }

  void _add(MessageRole role, String text, String lang) {
    _messages.add(ChatMessage(
      id: 'm${++_seq}',
      role: role,
      content: text,
      timestamp: DateTime.now(),
      languageCode: lang,
    ));
  }

  /// The topic of the last answer (null if the last reply was not an answer).
  String? get _lastAnswerTopic {
    for (final m in _messages.reversed) {
      if (m.isAssistant) return m.topicId;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
