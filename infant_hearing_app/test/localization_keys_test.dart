import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every text must exist in all four language files (English, Hindi, Kannada,
/// Marathi) with the same {placeholders} — otherwise users would see English
/// or raw key names. Texts read through getters count too, not only tr().
void main() {
  final arbDir = Directory('lib/core/localization/l10n');
  Map<String, String> load(String code) {
    final map = json.decode(File('${arbDir.path}/app_$code.arb').readAsStringSync()) as Map<String, dynamic>;
    return map.map((k, v) => MapEntry(k, v.toString()))..removeWhere((k, _) => k.startsWith('@'));
  }

  final langs = {for (final c in ['en', 'hi', 'kn', 'mr']) c: load(c)};

  final used = <String>{};
  // tr('key') anywhere, and the getters' _t('key') in AppLocalizations.
  final pattern = RegExp(r"""\b(?:tr|_t)\(\s*'([A-Za-z0-9_]+)'""");
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart')) continue;
    for (final m in pattern.allMatches(f.readAsStringSync())) {
      used.add(m.group(1)!);
    }
  }

  test('code uses translation keys', () {
    expect(used.length, greaterThan(300));
  });

  for (final code in langs.keys) {
    test('all used keys exist in app_$code.arb', () {
      final missing = used.where((k) => !langs[code]!.containsKey(k)).toList()..sort();
      expect(missing, isEmpty, reason: 'Missing in $code: $missing');
    });
  }

  for (final code in ['hi', 'kn', 'mr']) {
    test('every English text is translated in app_$code.arb', () {
      final missing = langs['en']!.keys.where((k) => !langs[code]!.containsKey(k)).toList()..sort();
      expect(missing, isEmpty, reason: 'Not translated in $code: $missing');
    });
  }

  test('placeholders match English', () {
    final ph = RegExp(r'\{[a-zA-Z]+\}');
    final problems = <String>[];
    for (final key in langs['en']!.keys) {
      final en = langs['en']![key];
      if (en == null) continue;
      final want = ph.allMatches(en).map((m) => m.group(0)).toList()..sort();
      for (final code in ['hi', 'kn', 'mr']) {
        final s = langs[code]![key];
        if (s == null) continue;
        final got = ph.allMatches(s).map((m) => m.group(0)).toList()..sort();
        if (got.join() != want.join()) problems.add('$code:$key');
      }
    }
    expect(problems, isEmpty, reason: problems.join(', '));
  });
}
