import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/providers/language_provider.dart';
import 'package:infant_hearing_app/core/services/tts_service.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/features/chatbot/providers/chatbot_provider.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_engine.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_message.dart';
import 'package:infant_hearing_app/features/chatbot/services/speech_service.dart';
import 'package:infant_hearing_app/features/chatbot/widgets/chat_bubble.dart';
import 'package:infant_hearing_app/features/chatbot/widgets/chat_input_bar.dart';
import 'package:infant_hearing_app/features/chatbot/widgets/chat_topic_groups.dart';

/// The baby-health assistant. It answers questions about baby hearing, baby
/// health and hospital visits in simple words, offline, in the app's language,
/// and politely declines anything else.
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  TtsService? _tts;
  SpeechService? _speech;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _tts = context.read<TtsService>();
        _speech = context.read<SpeechService>();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // The element is already deactivated here, so use the cached services.
    _tts?.stop();
    _speech?.stopListening();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _tts?.stop();
      _speech?.stopListening();
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || context.read<ChatbotProvider>().isLoading) return;
    _controller.clear();
    await _ask((chat) => chat.sendMessage(text));
  }

  Future<void> _askTopic(String topicId) => _ask((chat) => chat.askTopic(topicId));

  /// Asks, shows the answer and reads it aloud.
  Future<void> _ask(Future<ChatMessage?> Function(ChatbotProvider chat) ask) async {
    final chat = context.read<ChatbotProvider>();
    final tts = context.read<TtsService>();
    if (chat.isLoading) return;
    chat.setLanguage(context.read<LanguageProvider>().language);
    await tts.stop();
    final pending = ask(chat);
    _scrollToBottom();
    final reply = await pending;
    if (!mounted || reply == null) return;
    _scrollToBottom();
    await tts.speak(ChatEngine.forSpeech(reply.content, reply.languageCode), messageId: reply.id);
  }

  Future<void> _toggleMic() async {
    if (!mounted) return;
    final speech = context.read<SpeechService>();
    final lang = context.read<LanguageProvider>();
    final tts = context.read<TtsService>();

    if (speech.isListening) {
      await speech.stopListening();
      return;
    }

    await tts.stop();

    final started = await speech.startListening(
      sttLocale: lang.sttLocale,
      onResult: (words, isFinal) {
        _controller.text = words;
        if (isFinal && words.isNotEmpty) _send();
      },
    );
    if (started || !mounted) return;
    // Microphone refused (Android asks on the first tap of the mic). A phone
    // without speech recognition hides the mic instead.
    if (speech.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).microphonePermission)),
      );
    }
  }

  void _confirmClear(AppLocalizations l10n) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusL)),
        title: Text(l10n.chatbot, style: AppTextStyles.h3),
        content: Text(l10n.chatbotClearConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel, style: AppTextStyles.button.copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              context.read<TtsService>().stop();
              context.read<ChatbotProvider>().clearHistory();
              Navigator.pop(ctx);
            },
            child: Text(l10n.tr('clear'), style: AppTextStyles.button.copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  void _openAllTopics(AppLocalizations l10n) {
    final engine = context.read<ChatbotProvider>().engine;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, 0, AppSpacing.l, AppSpacing.xxl),
          children: [
            Text(l10n.tr('chatAllTopics'), style: AppTextStyles.h3),
            ChatTopicGroups(
              engine: engine,
              onTopic: (id) {
                Navigator.pop(ctx);
                _askTopic(id);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _scrollToBottom() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutQuart,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chat = context.watch<ChatbotProvider>();
    final speech = context.watch<SpeechService>();
    final tts = context.watch<TtsService>();
    final active = tts.isSpeaking || tts.isPaused || speech.isListening;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.chatbot, style: AppTextStyles.subheading1, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              tts.isSpeaking
                  ? l10n.chatbotNarrating
                  : tts.isPaused
                      ? l10n.tr('chatbotPaused')
                      : speech.isListening
                          ? l10n.chatbotListening
                          : l10n.chatbotReady,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(
                color: active ? AppColors.primary : AppColors.success,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          if (tts.isSpeaking || tts.isPaused)
            IconButton(
              tooltip: l10n.tr('chatStopReading'),
              icon: const Icon(Icons.stop_circle_rounded, color: AppColors.error),
              onPressed: tts.stop,
            ),
          IconButton(
            tooltip: l10n.tr('chatAllTopics'),
            icon: const Icon(Icons.list_alt_rounded),
            onPressed: () => _openAllTopics(l10n),
          ),
          if (chat.messages.isNotEmpty)
            IconButton(
              tooltip: l10n.tr('clear'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmClear(l10n),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: chat.messages.isEmpty
                ? _Welcome(engine: chat.engine, onTopic: _askTopic)
                : _conversation(chat, tts, l10n),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: ChatInputBar(
              controller: _controller,
              isListening: speech.isListening,
              isSttAvailable: speech.isAvailable,
              onSend: _send,
              onMicToggle: _toggleMic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _conversation(ChatbotProvider chat, TtsService tts, AppLocalizations l10n) {
    final messages = chat.messages;
    final last = messages.last;
    return ListView(
      controller: _scroll,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.l),
      children: [
        const _ScopeNote(),
        const SizedBox(height: AppSpacing.s),
        for (final msg in messages)
          Semantics(
            liveRegion: msg == last && msg.isAssistant,
            child: ChatBubble(
              message: msg,
              isSpeaking: tts.isSpeaking && tts.currentMessageId == msg.id,
              isPaused: tts.isPaused && tts.currentMessageId == msg.id,
              onSpeak: msg.isAssistant
                  ? () => tts.speak(ChatEngine.forSpeech(msg.content, msg.languageCode), messageId: msg.id)
                  : null,
              onPause: tts.pause,
              onResume: tts.resume,
              onStop: tts.stop,
            ),
          ),
        if (chat.isLoading)
          const Padding(padding: EdgeInsets.only(bottom: AppSpacing.l), child: _TypingIndicator())
        else if (last.isAssistant && last.suggestions.isNotEmpty)
          _Suggestions(engine: chat.engine, topicIds: last.suggestions, onTopic: _askTopic),
      ],
    );
  }
}

/// First screen: what the assistant is for, and every topic to tap.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.engine, required this.onTopic});

  final ChatEngine engine;
  final void Function(String topicId) onTopic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.xl, AppSpacing.l, AppSpacing.xxl),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.l),
            decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
            child: const Icon(Icons.support_agent_rounded, size: 44, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        Text(l10n.chatbotWelcome, textAlign: TextAlign.center, style: AppTextStyles.h3),
        const SizedBox(height: AppSpacing.s),
        Text(
          l10n.chatbotWelcomeSub,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.l),
        const _ScopeNote(),
        ChatTopicGroups(engine: engine, onTopic: onTopic),
      ],
    );
  }
}

/// What the assistant answers, and that it does not replace a doctor.
class _ScopeNote extends StatelessWidget {
  const _ScopeNote();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: AppColors.surfaceInfo,
        borderRadius: BorderRadius.circular(AppSpacing.radiusM),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: AppColors.primary),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              l10n.tr('chatScopeNote'),
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Topics offered after a reply.
class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.engine, required this.topicIds, required this.onTopic});

  final ChatEngine engine;
  final List<String> topicIds;
  final void Function(String topicId) onTopic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.locale.languageCode;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s, bottom: AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.tr('chatRelated'),
            style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w700, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              for (final id in topicIds)
                TopicChip(
                  label: engine.titleOf(id, lang),
                  urgent: id == ChatEngine.urgentTopicId,
                  onTap: () => onTopic(id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.m, top: AppSpacing.xs),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m, vertical: AppSpacing.s),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppSpacing.radiusL),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Dot(delay: 0),
            SizedBox(width: 4),
            _Dot(delay: 200),
            SizedBox(width: 4),
            _Dot(delay: 400),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  final int delay;
  const _Dot({required this.delay});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);

    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _ctrl,
      child: Container(
        width: 6,
        height: 6,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.textHint),
      ),
    );
  }
}
