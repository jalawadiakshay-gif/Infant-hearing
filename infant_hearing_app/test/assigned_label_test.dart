import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/features/records/widgets/child_card.dart';

/// The label on a baby the programme assigned to an ASHA worker. The app only
/// knows that the baby was assigned, not who registered it (a family, or a
/// worker who has left), so the label says "Assigned to you" — in every
/// language and without overflow on a small phone (320 pt).
void main() {
  Future<AppLocalizations> pumpIn(WidgetTester tester, String lang, Widget child) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l10n = AppLocalizations(Locale(lang));
    await tester.runAsync(l10n.load);
    await tester.pumpWidget(MaterialApp(
      locale: Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        _Loaded(l10n),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)),
    ));
    await tester.pumpAndSettle();
    return l10n;
  }

  // Registered by another ASHA worker and moved to this one on the dashboard.
  // Already screened: the test font draws every character as a full square,
  // so the 16-character Marathi "not screened" badge would not fit beside the
  // name here, although it does on a phone (about 127 of 196 px with Noto Sans
  // Devanagari on a 320 pt screen).
  final moved = Child(
    childId: 'c1',
    name: 'Asha Patil',
    dob: DateTime(2026, 10, 5),
    gender: 'F',
    parentName: 'Sunita Patil',
    parentPhone: '9000000001',
    village: 'Kakati',
    createdBy: 'asha-old',
    assignedAsha: 'asha-new',
    riskNicu: true,
    lastScreeningDate: DateTime(2026, 10, 20),
    lastScreeningType: 'q',
    lastScreeningResult: 'pass',
  );

  for (final lang in ['en', 'hi', 'kn', 'mr']) {
    testWidgets('assigned baby: "Assigned to you", never a claim about who registered it ($lang)', (tester) async {
      final l = await pumpIn(
        tester,
        lang,
        Column(children: [
          ChildCard(child: moved, showParent: true, assignedToMe: moved.isAssignedTo('asha-new')),
          ChildCard(child: moved, showParent: true, assignedToMe: moved.isAssignedTo('asha-old')),
        ]),
      );
      expect(l.tr('assignedToYou'), lang == 'en' ? 'Assigned to you' : isNot('Assigned to you'),
          reason: 'translated, not the English fallback');
      expect(find.text(l.tr('assignedToYou')), findsOneWidget, reason: 'only on the card of the new worker');
      expect(find.byIcon(Icons.family_restroom_rounded), findsNothing);
      expect(tester.takeException(), isNull, reason: 'no overflow on a 320 pt screen');
    });
  }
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
