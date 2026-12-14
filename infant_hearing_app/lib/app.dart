import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';
import 'package:infant_hearing_app/features/parent/providers/parent_provider.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/core/navigation/app_router.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/notifications/reminder_planner.dart';
import 'package:infant_hearing_app/core/services/notification_service.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/providers/language_provider.dart';
import 'package:infant_hearing_app/core/providers/app_provider.dart';
import 'package:infant_hearing_app/core/theme/app_theme.dart';
import 'package:infant_hearing_app/core/update/update_widgets.dart';

class InfantHearingApp extends StatefulWidget {
  const InfantHearingApp({super.key});

  @override
  State<InfantHearingApp> createState() => _InfantHearingAppState();
}

class _InfantHearingAppState extends State<InfantHearingApp> {
  late final GoRouter _router;
  late final AppProvider _app;

  @override
  void initState() {
    super.initState();
    // Create the router once and keep it stable across rebuilds
    _router = AppRouter.router(
      Listenable.merge([
        context.read<LanguageProvider>(),
        context.read<AuthProvider>(),
        context.read<AshaProvider>(),
        context.read<ParentProvider>(),
        context.read<BabyProvider>(),
        context.read<AppProvider>(), // Ensure app initialization triggers redirect
      ]),
    );
    // A tapped notification opens its screen once the session is ready.
    _app = context.read<AppProvider>();
    NotificationService.instance.taps.addListener(_openTappedNotification);
    _app.addListener(_openTappedNotification);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTappedNotification());
  }

  @override
  void dispose() {
    NotificationService.instance.taps.removeListener(_openTappedNotification);
    _app.removeListener(_openTappedNotification);
    super.dispose();
  }

  void _openTappedNotification() {
    final tap = NotificationService.instance.taps.value;
    if (tap == null || !mounted) return;
    // Not signed in / still loading: try again when the session is ready.
    if (!_app.isInitialized || !_app.authProvider.isAuthenticated) return;
    NotificationService.instance.taps.value = null;

    final isAsha = context.read<AshaProvider>().isLoggedIn;
    final childId = tap.childId;
    final knownChild = childId != null && context.read<BabyProvider>().childById(childId) != null;
    final String? target = switch (tap.route) {
      ReminderRoute.babyRecord when knownChild => isAsha ? RouteConstants.ashaInfantDetail : RouteConstants.childDetail,
      ReminderRoute.milestones when knownChild && !isAsha => RouteConstants.milestones,
      ReminderRoute.workAlerts when isAsha => RouteConstants.ashaNotifications,
      ReminderRoute.monthlyReport when isAsha => RouteConstants.ashaAshaReport,
      _ => null,
    };
    final extra = knownChild ? <String, dynamic>{'childId': childId} : null;

    // Opened from a closed app: start from home so Back returns there.
    // Already in the app: open the screen on top of what is showing.
    final here = _router.routerDelegate.currentConfiguration.uri.path;
    final starting = here.isEmpty || here == RouteConstants.root;
    if (starting) {
      _router.go(RouteConstants.mainLayout);
      if (target != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _router.push(target, extra: extra);
        });
      }
    } else if (target != null) {
      _router.push(target, extra: extra);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
        builder: (context, langProvider, child) {
          return MaterialApp.router(
            title: 'Baalshravya',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.light,
            locale: langProvider.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: _router, // Use the stable router instance
            // A build older than the programme allows shows only the
            // "please update" page.
            builder: (context, child) => UpdateGate(child: child ?? const SizedBox.shrink()),
          );
        },
    );
  }
}
