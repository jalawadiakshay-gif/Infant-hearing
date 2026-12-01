import 'package:flutter/material.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_engine.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_topics.dart';

/// Every topic the assistant can answer, in groups (Hearing check, Results…).
class ChatTopicGroups extends StatelessWidget {
  const ChatTopicGroups({super.key, required this.engine, required this.onTopic});

  final ChatEngine engine;
  final void Function(String topicId) onTopic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: group, value: ids) in chatTopicGroups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.l, bottom: AppSpacing.s),
            child: Semantics(
              header: true,
              child: Text(
                l10n.tr(group),
                style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
            ),
          ),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              for (final id in ids)
                TopicChip(
                  label: engine.titleOf(id, lang),
                  urgent: id == ChatEngine.urgentTopicId,
                  onTap: () => onTopic(id),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A tappable topic. The danger-signs topic is red with a warning icon.
class TopicChip extends StatelessWidget {
  const TopicChip({super.key, required this.label, required this.onTap, this.urgent = false});

  final String label;
  final VoidCallback onTap;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final color = urgent ? AppColors.error : AppColors.primary;
    final shape = StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.35)));
    return Semantics(
      button: true,
      child: Material(
        color: urgent ? AppColors.surfaceError : AppColors.primaryLight,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m, vertical: AppSpacing.s),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (urgent) ...[
                    Icon(Icons.warning_amber_rounded, size: 18, color: color),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600, color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
