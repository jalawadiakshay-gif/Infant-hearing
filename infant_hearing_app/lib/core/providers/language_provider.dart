import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:infant_hearing_app/core/constants/app_language.dart';

/// The app's language. English is the default; the user can switch at any
/// time (first screen, Home, Profile) and the choice is remembered.
class LanguageProvider extends ChangeNotifier {
  static const String _key = 'selected_language_code';

  /// Used until the user chooses another language.
  static const AppLanguage defaultLanguage = AppLanguage.english;

  AppLanguage _language = defaultLanguage;
  bool _initialized = false;

  // ── Getters ──────────────────────────────────────────────────────────────
  AppLanguage get language => _language;
  AppLanguage get currentLanguage => _language;
  Locale get locale => Locale(_language.code);
  bool get initialized => _initialized;

  String get languageCode => _language.code;
  String get ttsLocale => _language.ttsLocale;
  String get sttLocale => _language.sttLocale;

  // ── Initialization ───────────────────────────────────────────────────────
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    _language = saved != null ? AppLanguage.fromCode(saved) : defaultLanguage;
    _initialized = true;
    notifyListeners();
  }

  // ── Mutation ─────────────────────────────────────────────────────────────
  Future<void> setLanguage(AppLanguage lang) async {
    _language = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, lang.code);
    notifyListeners();
  }
}
