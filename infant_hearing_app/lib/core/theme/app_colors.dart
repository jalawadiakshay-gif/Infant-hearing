import 'package:flutter/material.dart';

/// Baalshravya clinical colour palette.
///
/// Designed for hospital / public-health use:
///  * one calm "hospital blue" brand colour and one supporting teal;
///  * neutral cool-grey surfaces so clinical data stands out;
///  * status colours (pass / monitor / refer) that meet WCAG AA (≥4.5:1)
///    as TEXT on white, and are never the only signal — every status is
///    also shown with an icon and a word (colour-blind safe).
class AppColors {
  // ── Brand ────────────────────────────────────────────────────────────────
  /// Hospital blue — primary actions, links, selected states.
  static const Color primary = Color(0xFF0B63B6);
  static const Color primaryLight = Color(0xFFE6F0FA);
  static const Color primaryDark = Color(0xFF084C8D);

  /// Medical teal — secondary accents (hearing / sound).
  static const Color secondary = Color(0xFF0E7C86);
  static const Color secondaryLight = Color(0xFFE2F3F4);
  static const Color secondaryDark = Color(0xFF0A5E66);

  /// Muted indigo — used ONLY for AI-assist elements, so the user can always
  /// tell an AI suggestion apart from a clinical result.
  static const Color accent = Color(0xFF4F55C9);
  static const Color accentLight = Color(0xFFEDEEFB);

  // ── Surfaces ─────────────────────────────────────────────────────────────
  static const Color background = Color(0xFFF3F6F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFEEF2F6);
  static const Color border = Color(0xFFD9E1EA);
  static const Color divider = Color(0xFFE6EBF1);

  // ── Text (contrast on white: 15.9 / 7.4 / 4.8 : 1) ──────────────────────
  static const Color textPrimary = Color(0xFF0F1E2E);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textHint = Color(0xFF64748B);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnSecondary = Color(0xFFFFFFFF);

  // ── Clinical status (text-safe on white) ─────────────────────────────────
  /// PASS / normal / completed.
  static const Color success = Color(0xFF1B7F3B);
  /// ERROR / REFER / urgent.
  static const Color error = Color(0xFFC62828);
  /// MONITOR / caution / due soon.
  static const Color warning = Color(0xFFB45309);
  /// Information.
  static const Color info = Color(0xFF0B63B6);
  static const Color scrim = Color(0x99000000);

  // ── Status surfaces (backgrounds behind status text) ────────────────────
  static const Color surfaceSuccess = Color(0xFFE8F5EC);
  static const Color surfaceError = Color(0xFFFDECEC);
  static const Color surfaceWarning = Color(0xFFFEF3E2);
  static const Color surfaceInfo = Color(0xFFE6F0FA);

  // ── Gradients (used sparingly: headers and hero cards only) ─────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF0B63B6), Color(0xFF0A4F94)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient headerGradient = LinearGradient(
    colors: [Color(0xFF0B63B6), Color(0xFF0E7C86)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient aiGradient = LinearGradient(
    colors: [Color(0xFF4F55C9), Color(0xFF0B63B6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ── Elevation ────────────────────────────────────────────────────────────
  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x0F0F1E2E),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];
}
