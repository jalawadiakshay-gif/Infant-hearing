import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../theme/app_colors.dart';

/// Normalised screening outcome used everywhere in the UI.
///
/// Firestore stores `pass` / `monitor` / `refer` (and older app versions
/// stored BOA enum names). Every screen maps through [ResultLevel.of] so a
/// child's status is shown identically on every screen — never hard-coded.
enum ResultLevel {
  pass,
  monitor,
  refer,

  /// Registered but not yet screened.
  pending;

  static ResultLevel of(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'pass':
      case 'low':
      case 'favorablehearingresponse':
        return ResultLevel.pass;
      case 'monitor':
      case 'medium':
        return ResultLevel.monitor;
      case 'refer':
      case 'high':
      case 'suspectedhearingloss':
        return ResultLevel.refer;
      default:
        return ResultLevel.pending;
    }
  }

  Color get color => switch (this) {
        ResultLevel.pass => AppColors.success,
        ResultLevel.monitor => AppColors.warning,
        ResultLevel.refer => AppColors.error,
        ResultLevel.pending => AppColors.textSecondary,
      };

  Color get surface => switch (this) {
        ResultLevel.pass => AppColors.surfaceSuccess,
        ResultLevel.monitor => AppColors.surfaceWarning,
        ResultLevel.refer => AppColors.surfaceError,
        ResultLevel.pending => AppColors.surfaceVariant,
      };

  IconData get icon => switch (this) {
        ResultLevel.pass => Icons.check_circle_rounded,
        ResultLevel.monitor => Icons.visibility_rounded,
        ResultLevel.refer => Icons.local_hospital_rounded,
        ResultLevel.pending => Icons.schedule_rounded,
      };

  /// One-word status ("Pass", "Monitor", "Refer", "Not screened").
  String label(AppLocalizations l) => switch (this) {
        ResultLevel.pass => l.tr('statusPass'),
        ResultLevel.monitor => l.tr('statusMonitor'),
        ResultLevel.refer => l.tr('statusRefer'),
        ResultLevel.pending => l.tr('statusNotScreened'),
      };

  /// Plain-language meaning, written for parents and ASHA workers.
  String meaning(AppLocalizations l) => switch (this) {
        ResultLevel.pass => l.tr('meaningPass'),
        ResultLevel.monitor => l.tr('meaningMonitor'),
        ResultLevel.refer => l.tr('meaningRefer'),
        ResultLevel.pending => l.tr('meaningPending'),
      };

  /// Severity for sorting (refer first).
  int get priority => switch (this) {
        ResultLevel.refer => 0,
        ResultLevel.monitor => 1,
        ResultLevel.pending => 2,
        ResultLevel.pass => 3,
      };
}

/// Display helpers for screening types stored in Firestore ('q' / 'boa').
String screeningTypeLabel(AppLocalizations l, String type) =>
    type == 'boa' ? l.tr('typeBoa') : l.tr('typeQuestionnaire');

IconData screeningTypeIcon(String type) =>
    type == 'boa' ? Icons.graphic_eq_rounded : Icons.assignment_rounded;

/// Gender values have been stored as 'M'/'F'/'O' and 'Male'/'Female'.
String genderLabel(AppLocalizations l, String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'm':
    case 'male':
      return l.tr('genderMale');
    case 'f':
    case 'female':
      return l.tr('genderFemale');
    case '':
      return '—';
    default:
      return l.tr('genderOther');
  }
}

/// "3 months", "2 weeks", "10 days" — age in the unit a clinician would use.
String ageLabel(AppLocalizations l, DateTime dob, {DateTime? at}) {
  final now = at ?? DateTime.now();
  final days = now.difference(dob).inDays;
  if (days < 0) return '—';
  if (days < 14) return l.tr('ageDays').replaceAll('{n}', '$days');
  if (days < 90) return l.tr('ageWeeks').replaceAll('{n}', '${days ~/ 7}');
  var months = (now.year - dob.year) * 12 + now.month - dob.month;
  if (now.day < dob.day) months--;
  if (months < 24) return l.tr('ageMonthsN').replaceAll('{n}', '$months');
  return l.tr('ageYears').replaceAll('{n}', '${months ~/ 12}');
}
