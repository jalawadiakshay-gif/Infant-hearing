import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_engine.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_message.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_topics.dart';
import 'package:infant_hearing_app/features/chatbot/widgets/chat_bubble.dart';
import 'package:infant_hearing_app/features/chatbot/widgets/chat_topic_groups.dart';

/// The chat pieces must fit a small phone (320 pt wide) in every language.
void main() {
  final engine = ChatEngine();

  Future<void> pumpIn(WidgetTester tester, String lang, Widget child) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The texts are read from asset files: load them outside the fake clock.
    final l10n = AppLocalizations(Locale(lang));
    await tester.runAsync(l10n.load);
    await tester.pumpWidget(MaterialApp(
      locale: Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        _Loaded(l10n),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)),
    ));
    await tester.pumpAndSettle();
  }

  for (final lang in ['en', 'hi', 'kn', 'mr']) {
    testWidgets('topic groups fit and open a topic ($lang)', (tester) async {
      String? tapped;
      await pumpIn(tester, lang, ChatTopicGroups(engine: engine, onTopic: (id) => tapped = id));
      expect(tester.takeException(), isNull);
      expect(find.byType(TopicChip), findsNWidgets(chatTopics.length));
      final title = engine.titleOf('result_refer', lang);
      await tester.ensureVisible(find.text(title));
      await tester.tap(find.text(title));
      expect(tapped, 'result_refer');
    });

    testWidgets('an urgent answer is marked and fits ($lang)', (tester) async {
      final reply = engine.answerTopic('danger_signs', lang);
      await pumpIn(
        tester,
        lang,
        ChatBubble(
          message: ChatMessage(
            id: 'm1',
            role: MessageRole.assistant,
            content: reply.text,
            timestamp: DateTime(2026),
            languageCode: lang,
            kind: reply.kind,
            topicId: reply.topicId,
          ),
          onSpeak: () {},
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
    });
  }
}

class _Loaded extends LocalizationsDelegate<AppLocalizations> {
  const _Loaded(this.l10n);
  final AppLocalizations l10n;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(l10n);

  @override
  bool shouldReload(_Loaded old) => false;
}
