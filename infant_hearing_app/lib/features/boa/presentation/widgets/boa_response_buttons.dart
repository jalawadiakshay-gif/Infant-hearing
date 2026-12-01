import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';

import '../../domain/boa_models.dart';

/// The observer's judgement buttons. Large touch targets, distinct colours AND
/// icons (not colour alone), and an optional "AI suggests" marker that never
/// pre-selects — the observer must always tap.
class BoaResponseButtons extends StatelessWidget {
  final void Function(BoaResponse) onResponse;
  final BoaResponse? suggested;

  const BoaResponseButtons({super.key, required this.onResponse, this.suggested});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.tr('btYourObservation').toUpperCase(),
            style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w800, letterSpacing: 1, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        _ResponseButton(
          label: l10n.boaResponse,
          hint: l10n.tr('btResponseHint'),
          icon: Icons.check_circle_rounded,
          color: AppColors.success,
          suggested: suggested == BoaResponse.responseDetected,
          onTap: () => onResponse(BoaResponse.responseDetected),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ResponseButton(
                label: l10n.boaNoResponse,
                icon: Icons.cancel_rounded,
                color: AppColors.error,
                suggested: suggested == BoaResponse.noResponse,
                onTap: () => onResponse(BoaResponse.noResponse),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ResponseButton(
                label: l10n.boaUncertain,
                icon: Icons.help_rounded,
                color: const Color(0xFFB45309), // amber 700 — AA on white
                suggested: suggested == BoaResponse.uncertain,
                onTap: () => onResponse(BoaResponse.uncertain),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ResponseButton extends StatelessWidget {
  final String label;
  final String? hint;
  final IconData icon;
  final Color color;
  final bool suggested;
  final VoidCallback onTap;

  const _ResponseButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.hint,
    this.suggested = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.tr('btRecordSemantics', {'label': label})}${suggested ? ' ${l10n.tr('btAiSuggestion')}' : ''}',
      child: Material(
        color: color.withValues(alpha: suggested ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.mediumImpact();
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: suggested ? 0.9 : 0.35),
                  width: suggested ? 2 : 1.2),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label,
                          style: AppTextStyles.bodyLarge
                              .copyWith(fontWeight: FontWeight.w800, color: color)),
                      if (hint != null)
                        Text(hint!,
                            style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                if (suggested)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('AI',
                        style: TextStyle(
                            color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
