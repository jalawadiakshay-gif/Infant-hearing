import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/clinical/result_level.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/features/auth/widgets/auth_header.dart';

/// WCAG 2.x contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('Design tokens & accessibility', () {
    test('clinical text colours meet WCAG AA (4.5:1) on white', () {
      for (final c in [
        AppColors.textPrimary,
        AppColors.textSecondary,
        AppColors.textHint,
        AppColors.primary,
        AppColors.success,
        AppColors.warning,
        AppColors.error,
      ]) {
        expect(contrast(c, Colors.white), greaterThanOrEqualTo(4.5), reason: '$c');
      }
    });

    test('status colours stay readable on their own tinted surfaces', () {
      for (final level in ResultLevel.values) {
        expect(contrast(level.color, level.surface), greaterThanOrEqualTo(4.0), reason: '$level');
        expect(level.surface.computeLuminance(), greaterThan(0.75), reason: '$level surface');
      }
    });

    test('white text on primary buttons meets WCAG AA', () {
      expect(contrast(Colors.white, AppColors.primary), greaterThanOrEqualTo(4.5));
      expect(contrast(Colors.white, AppColors.error), greaterThanOrEqualTo(4.5));
      expect(contrast(Colors.white, AppColors.warning), greaterThanOrEqualTo(4.5));
    });

    test('result mapping covers stored values from all app versions', () {
      expect(ResultLevel.of('pass'), ResultLevel.pass);
      expect(ResultLevel.of('favorableHearingResponse'), ResultLevel.pass);
      expect(ResultLevel.of('monitor'), ResultLevel.monitor);
      expect(ResultLevel.of('refer'), ResultLevel.refer);
      expect(ResultLevel.of('suspectedHearingLoss'), ResultLevel.refer);
      expect(ResultLevel.of('new'), ResultLevel.pending);
      expect(ResultLevel.of(null), ResultLevel.pending);
    });

    // The sign-up screen once showed an old placeholder name ("SoundStart").
    for (final (lang, name, tagline) in [
      ('en', 'Baalshravya', 'Infant Hearing Screening'),
      ('hi', 'बालश्रव्य', 'शिशु श्रवण जांच'),
    ]) {
      testWidgets('AuthBrand shows the logo and the app name ($lang)', (WidgetTester tester) async {
        // The texts are read from asset files: load them outside the fake clock.
        final l10n = AppLocalizations(Locale(lang));
        await tester.runAsync(l10n.load);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(lang),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              _Loaded(l10n),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: AuthBrand()),
          ),
        );

        expect(find.text(name), findsOneWidget);
        expect(find.text(tagline), findsOneWidget);
        expect(find.text('SoundStart'), findsNothing);
        expect(find.byType(Image), findsOneWidget);
      });
    }
  });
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
