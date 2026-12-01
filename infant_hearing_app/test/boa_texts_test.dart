import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The BOA test screens are translated through keys that are passed around
/// as values (controller messages, enum labels), not only as tr('key') — so
/// check every such key exists in all four languages.
void main() {
  test('every BOA screen text exists in all four languages', () {
    final keys = <String>{};
    final pattern = RegExp(r"'((?:bt|br)[A-Z][A-Za-z0-9]+)'");
    for (final f in Directory('lib/features/boa').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      keys.addAll(pattern.allMatches(f.readAsStringSync()).map((m) => m.group(1)!));
    }
    expect(keys.length, greaterThan(100));
    for (final lang in ['en', 'hi', 'kn', 'mr']) {
      final arb = json.decode(File('lib/core/localization/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;
      final missing = keys.where((k) => (arb[k] as String?)?.trim().isNotEmpty != true).toList()..sort();
      expect(missing, isEmpty, reason: 'missing in $lang');
    }
  });

  test('the BOA screens show no hard-coded English sentences', () {
    // A capitalised English phrase of 3+ words inside quotes, outside
    // debug output and comments, would be text the user sees untranslated.
    final sentence = RegExp(r"'[A-Z][a-z]+(?: [a-z/—–-]+){2,}[^']*'");
    final offenders = <String>[];
    for (final path in [
      'lib/features/boa/presentation/pages/boa_test_screen.dart',
      'lib/features/boa/presentation/pages/boa_result_screen.dart',
      'lib/features/boa/presentation/pages/boa_intro_screen.dart',
      'lib/features/boa/presentation/pages/boa_wizard_screen.dart',
      'lib/features/boa/presentation/widgets/boa_response_buttons.dart',
    ]) {
      final lines = File(path).readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//') || line.startsWith('///') || line.contains('debugPrint')) continue;
        if (sentence.hasMatch(line)) offenders.add('$path:${i + 1}: $line');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
