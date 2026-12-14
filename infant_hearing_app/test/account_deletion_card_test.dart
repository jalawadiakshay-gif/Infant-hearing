import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/features/profile/widgets/account_deletion_card.dart';

/// Profile → Your data: ask for deletion, and see / cancel a request —
/// on a small phone (320 pt) in every language.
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

  for (final lang in ['en', 'hi', 'kn', 'mr']) {
    testWidgets('not asked yet: one tap starts the request ($lang)', (tester) async {
      var asked = 0, cancelled = 0;
      final l = await pumpIn(
        tester,
        lang,
        AccountDeletionCard(requestedAt: null, onRequest: () => asked++, onCancel: () => cancelled++),
      );
      expect(find.text(l.tr('deleteAccount')), findsOneWidget);
      expect(find.text(l.tr('deleteRequestedTitle')), findsNothing);
      await tester.tap(find.text(l.tr('deleteAccount')));
      expect((asked, cancelled), (1, 0));
      expect(tester.takeException(), isNull, reason: 'no overflow on a 320 pt screen');
    });

    testWidgets('asked: shows the date and can be cancelled ($lang)', (tester) async {
      var asked = 0, cancelled = 0;
      final l = await pumpIn(
        tester,
        lang,
        AccountDeletionCard(
          requestedAt: DateTime(2026, 12, 6, 10, 30),
          onRequest: () => asked++,
          onCancel: () => cancelled++,
        ),
      );
      expect(find.text(l.tr('deleteRequestedTitle')), findsOneWidget);
      expect(find.textContaining('6 Dec 2026'), findsOneWidget);
      expect(find.text(l.tr('deleteAccount')), findsNothing, reason: 'no second request while one is waiting');
      await tester.tap(find.text(l.tr('deleteCancel')));
      expect((asked, cancelled), (0, 1));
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
