import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/app_localizations.dart';

/// Opens the phone's dialler / SMS app for a parent's number.
///
/// Nothing is sent automatically: the health worker sees the prepared
/// message in the SMS app and decides to send it.
class ContactActions {
  /// Normalises Indian mobile numbers to +91XXXXXXXXXX.
  static String? normalise(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    if (digits.length == 11 && digits.startsWith('0')) return '+91${digits.substring(1)}';
    return null;
  }

  static bool canContact(String raw) => normalise(raw) != null;

  static Future<void> call(BuildContext context, String raw) async {
    final number = normalise(raw);
    if (number == null) {
      _fail(context);
      return;
    }
    final ok = await launchUrl(Uri(scheme: 'tel', path: number));
    if (!ok && context.mounted) _fail(context);
  }

  static Future<void> sms(BuildContext context, String raw, String body) async {
    final number = normalise(raw);
    if (number == null) {
      _fail(context);
      return;
    }
    // Encode with %20 (not '+') — some SMS apps show '+' literally.
    final ok = await launchUrl(Uri.parse('sms:$number?body=${Uri.encodeComponent(body)}'));
    if (!ok && context.mounted) _fail(context);
  }

  static void _fail(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).tr('contactFailed'))),
    );
  }
}
