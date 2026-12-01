import 'chat_engine.dart';

enum MessageRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    required this.languageCode,
    this.kind,
    this.topicId,
    this.suggestions = const [],
  });

  final String id;
  final MessageRole role;
  final String content;
  final DateTime timestamp;

  /// Language the text is in (en/hi/kn/mr), for reading it aloud.
  final String languageCode;

  /// For assistant messages: what kind of reply it was.
  final ChatReplyKind? kind;

  /// For answers: the topic answered.
  final String? topicId;

  /// Topic ids offered after this message.
  final List<String> suggestions;

  bool get isUser => role == MessageRole.user;
  bool get isAssistant => role == MessageRole.assistant;
  bool get isUrgent => kind == ChatReplyKind.urgent;
}
