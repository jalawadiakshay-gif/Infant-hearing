import 'chat_keywords.dart';
import 'chat_topics.dart';

/// What kind of reply the assistant gave.
enum ChatReplyKind {
  /// An answer from the topic list.
  topic,

  /// The danger-signs answer (go to hospital / call 108).
  urgent,
  greeting,
  thanks,

  /// About babies or health, but there is no answer for it: ask a health worker.
  unknown,

  /// Not about babies, health or hospitals: politely declined.
  outOfScope,
}

class ChatReply {
  const ChatReply({required this.kind, required this.text, this.topicId, this.suggestions = const []});

  final ChatReplyKind kind;
  final String text;
  final String? topicId;

  /// Topic ids to offer next.
  final List<String> suggestions;

  bool get answered => kind == ChatReplyKind.topic || kind == ChatReplyKind.urgent;
}

/// Answers questions about baby hearing, baby health and hospital visits.
///
/// Works fully offline: it matches the question to a topic with the keywords
/// in chat_keywords.dart and replies only with texts from chat_topics.dart, so
/// it never answers anything outside this domain and never makes up medical
/// advice. Questions about anything else get a polite "I can only answer…".
class ChatEngine {
  ChatEngine({
    List<ChatTopic> topics = chatTopics,
    Map<String, Map<String, int>> keywords = chatTopicKeywords,
  })  : _topics = topics,
        _byId = {for (final t in topics) t.id: t},
        _patterns = {
          for (final t in topics)
            t.id: [
              for (final e in (keywords[t.id] ?? const <String, int>{}).entries)
                if (_Pattern.parse(e.key, e.value) case final p?) p,
            ],
        };

  /// The topic whose answer always comes first when its strongest words appear.
  static const urgentTopicId = 'danger_signs';

  /// Score a topic needs before it is given as the answer.
  static const answerScore = 3;

  final List<ChatTopic> _topics;
  final Map<String, ChatTopic> _byId;
  final Map<String, List<_Pattern>> _patterns;

  static final _domain = _Pattern.all(chatDomainWords);
  static final _offTopic = _Pattern.all(chatOffTopicWords);
  static final _greetings = chatGreetingWords.map(normalize).toSet();
  static final _thanks = chatThanksWords.map(normalize).toSet();

  List<ChatTopic> get topics => List.unmodifiable(_topics);
  ChatTopic? topic(String id) => _byId[id];

  /// The reply to a typed or spoken question, in language [lang] (en/hi/kn/mr).
  ///
  /// [previousTopic]: the topic of the last answer, so a follow-up like "and
  /// yellow eyes?" is understood when it is about that topic or a related one.
  ChatReply reply(String question, String lang, {String? previousTopic}) {
    final tokens = tokenize(question);
    if (tokens.isEmpty) return _reply(ChatReplyKind.greeting, 'greeting', lang, chatStarterTopics);

    final hasDomainWord = _domain.any((p) => p.foundIn(tokens));
    final offTopic = !hasDomainWord && _offTopic.any((p) => p.foundIn(tokens));
    final scores = [for (var i = 0; i < _topics.length; i++) _score(i, tokens)];

    final previous = previousTopic == null ? null : _byId[previousTopic];
    bool followsOn(ChatTopic t) =>
        previous != null && (t.id == previous.id || previous.related.contains(t.id) || t.related.contains(previous.id));
    bool qualifies(_Score s) =>
        s.score >= answerScore &&
        (s.strong >= 5 || hasDomainWord || (!offTopic && (s.strong >= 4 || followsOn(s.topic))));
    final ranked = scores.where(qualifies).toList()..sort(_Score.compare);

    // Safety first: a clear danger sign always gets the "go to hospital" answer.
    for (final s in scores) {
      if (s.topic.id == urgentTopicId && s.strong >= 5) {
        return _answer(s.topic, lang, ranked.where((r) => r.topic.id != urgentTopicId));
      }
    }
    if (ranked.isNotEmpty) return _answer(ranked.first.topic, lang, ranked.skip(1));

    if (tokens.every((t) => _greetings.contains(t) || _thanks.contains(t))) {
      final thanks = tokens.any(_thanks.contains);
      return _reply(thanks ? ChatReplyKind.thanks : ChatReplyKind.greeting, thanks ? 'thanks' : 'greeting', lang,
          chatStarterTopics);
    }

    // Topics the question touched, offered as chips.
    final near = [
      if (!offTopic)
        for (final s in scores.where((s) => s.score > 0).toList()..sort(_Score.compare)) s.topic.id,
      ...chatStarterTopics,
    ];
    // About a baby or health (or a follow-up like "what should I do?"), but
    // not something we have an answer for.
    if (hasDomainWord || (previous != null && !offTopic)) return _reply(ChatReplyKind.unknown, 'unknown', lang, near);
    return _reply(ChatReplyKind.outOfScope, 'outOfScope', lang, near);
  }

  /// The answer for a topic the user tapped.
  ChatReply answerTopic(String topicId, String lang) {
    final t = _byId[topicId];
    if (t == null) return _reply(ChatReplyKind.unknown, 'unknown', lang, chatStarterTopics);
    return _answer(t, lang, const []);
  }

  String titleOf(String topicId, String lang) => _byId[topicId]?.titleIn(lang) ?? topicId;

  ChatReply _answer(ChatTopic t, String lang, Iterable<_Score> others) => ChatReply(
        kind: t.id == urgentTopicId ? ChatReplyKind.urgent : ChatReplyKind.topic,
        text: t.answerIn(lang),
        topicId: t.id,
        // A second topic the question also matched comes first.
        suggestions: _pick([for (final o in others.take(1)) o.topic.id, ...t.related], exclude: t.id),
      );

  ChatReply _reply(ChatReplyKind kind, String key, String lang, List<String> suggestions) => ChatReply(
        kind: kind,
        text: chatReplies[key]![lang] ?? chatReplies[key]!['en']!,
        suggestions: _pick(suggestions),
      );

  List<String> _pick(List<String> ids, {String? exclude}) {
    final out = <String>[];
    for (final id in ids) {
      if (id == exclude || out.contains(id) || !_byId.containsKey(id)) continue;
      out.add(id);
      if (out.length == 3) break;
    }
    return out;
  }

  _Score _score(int order, List<String> tokens) {
    final topic = _topics[order];
    final hits = <(_Pattern, int)>[];
    for (final p in _patterns[topic.id]!) {
      for (var i = 0; i < tokens.length; i++) {
        if (p.matchesAt(tokens, i)) hits.add((p, i));
      }
    }
    // Strongest and longest first; a word only counts once per topic.
    hits.sort((a, b) {
      final w = b.$1.weight.compareTo(a.$1.weight);
      return w != 0 ? w : b.$1.words.length.compareTo(a.$1.words.length);
    });
    final used = List<bool>.filled(tokens.length, false);
    final counted = <_Pattern>{};
    var score = 0, strong = 0;
    for (final (p, start) in hits) {
      final end = start + p.words.length;
      if (counted.contains(p) || used.sublist(start, end).contains(true)) continue;
      used.fillRange(start, end, true);
      counted.add(p);
      score += p.weight;
      if (p.weight > strong) strong = p.weight;
    }
    return _Score(topic, order, score, strong);
  }

  /// Text for read-aloud: no bullets, a pause at each line, "0–3" read as a range.
  static String forSpeech(String text, String lang) {
    const to = {'en': 'to', 'hi': 'से', 'kn': 'ರಿಂದ', 'mr': 'ते'};
    final stop = lang == 'hi' || lang == 'mr' ? '।' : '.';
    final lines = text
        .replaceAllMapped(RegExp(r'(\d)\s*[–-]\s*(\d)'), (m) => '${m[1]} ${to[lang] ?? 'to'} ${m[2]}')
        .split('\n')
        .map((l) => l.replaceFirst(RegExp(r'^\s*•\s*'), '').trim())
        .where((l) => l.isNotEmpty);
    return lines.map((l) => RegExp(r'[.,:;!?।]$').hasMatch(l) ? l : '$l$stop').join(' ');
  }

  static final _separators = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

  /// Devanagari letters with a dot (nukta) → the plain letter.
  static const _nuktaLetters = {
    0x0958: 0x0915, 0x0959: 0x0916, 0x095A: 0x0917, 0x095B: 0x091C,
    0x095C: 0x0921, 0x095D: 0x0922, 0x095E: 0x092B, 0x095F: 0x092F,
  };

  /// Lower case, no punctuation, and one spelling for common variants, so
  /// "ज़रूरी" matches "जरूरी" and "ಇಯರ್‌ಫೋನ್" matches "ಇಯರ್ಫೋನ್".
  static String normalize(String text) {
    final b = StringBuffer();
    for (final r in text.toLowerCase().runes) {
      if (r == 0x093C || r == 0x200B || r == 0x200C || r == 0x200D || r == 0x2060 || r == 0xFEFF) continue;
      if (r == 0x0901) {
        b.writeCharCode(0x0902); // chandrabindu → anusvara (जाँच = जांच)
      } else if (r == 0x0972) {
        b
          ..writeCharCode(0x0905)
          ..writeCharCode(0x0945); // ॲ → अॅ
      } else if (_nuktaLetters[r] case final base?) {
        b.writeCharCode(base);
      } else if (r >= 0x0966 && r <= 0x096F) {
        b.writeCharCode(0x30 + r - 0x0966); // ० … ९
      } else if (r >= 0x0CE6 && r <= 0x0CEF) {
        b.writeCharCode(0x30 + r - 0x0CE6); // ೦ … ೯
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString().replaceAll(_separators, ' ').trim();
  }

  static List<String> tokenize(String text) {
    final n = normalize(text);
    return n.isEmpty ? const [] : n.split(' ');
  }
}

class _Score {
  _Score(this.topic, this.order, this.score, this.strong);
  final ChatTopic topic;
  final int order;
  final int score;

  /// Weight of the strongest keyword found.
  final int strong;

  /// Highest score first; on a tie the topic earlier in the list.
  static int compare(_Score a, _Score b) {
    final s = b.score.compareTo(a.score);
    return s != 0 ? s : a.order.compareTo(b.order);
  }
}

class _Pattern {
  _Pattern(this.words, this.prefix, this.weight);

  final List<String> words;
  final List<bool> prefix;
  final int weight;

  static _Pattern? parse(String raw, int weight) {
    final words = <String>[];
    final prefix = <bool>[];
    for (final part in raw.trim().split(RegExp(r'\s+'))) {
      final isPrefix = part.endsWith('*');
      final norm = ChatEngine.normalize(isPrefix ? part.substring(0, part.length - 1) : part);
      if (norm.isEmpty) continue;
      final pieces = norm.split(' ');
      for (var i = 0; i < pieces.length; i++) {
        words.add(pieces[i]);
        prefix.add(isPrefix && i == pieces.length - 1);
      }
    }
    return words.isEmpty ? null : _Pattern(words, prefix, weight);
  }

  static List<_Pattern> all(Iterable<String> raw) => [
        for (final r in raw)
          if (parse(r, 1) case final p?) p,
      ];

  bool matchesAt(List<String> tokens, int i) {
    if (i + words.length > tokens.length) return false;
    for (var j = 0; j < words.length; j++) {
      final t = tokens[i + j];
      if (prefix[j] ? !t.startsWith(words[j]) : t != words[j]) return false;
    }
    return true;
  }

  bool foundIn(List<String> tokens) {
    for (var i = 0; i < tokens.length; i++) {
      if (matchesAt(tokens, i)) return true;
    }
    return false;
  }
}
